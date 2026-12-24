library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity digilent_jstk2 is
    generic (
        DELAY_US      : integer := 25;
        CLKFREQ       : integer := 100_000_000;
        SPI_SCLKFREQ  : integer := 5000
    );
    port (
        aclk    : in  std_logic;
        aresetn : in  std_logic;

        -- AXIS TX
        m_axis_tvalid : out std_logic;
        m_axis_tdata  : out std_logic_vector(7 downto 0);
        m_axis_tready : in  std_logic;

        -- AXIS RX
        s_axis_tvalid : in  std_logic;
        s_axis_tdata  : in  std_logic_vector(7 downto 0);

        -- Joystick outputs
        jstk_x      : out std_logic_vector(9 downto 0);
        jstk_y      : out std_logic_vector(9 downto 0);
        btn_jstk    : out std_logic;
        btn_trigger : out std_logic;

        -- RGB LED inputs
        led_r : in std_logic_vector(7 downto 0);
        led_g : in std_logic_vector(7 downto 0);
        led_b : in std_logic_vector(7 downto 0)
    );
end entity digilent_jstk2;

architecture rtl of digilent_jstk2 is


    constant HEADER : std_logic_vector(7 downto 0) := x"84";


    constant DELAY_CYCLES : integer :=
        (CLKFREQ / 1_000_000) * DELAY_US +
        (CLKFREQ / SPI_SCLKFREQ);

    type state_type is (
        WAIT_DELAY,
        EXCHANGE,
        UPDATE_OUTPUTS,
        LINK_FAULT
    );

    signal state : state_type := WAIT_DELAY;

    -- More than twice the nominal five-byte SPI transaction duration.
    constant EXCHANGE_LIMIT : integer := 100 * (CLKFREQ / SPI_SCLKFREQ) + DELAY_CYCLES;
    signal exchange_counter : integer range 0 to EXCHANGE_LIMIT := 0;
    signal delay_counter : integer range 0 to DELAY_CYCLES := 0;

    signal tx_index : integer range 0 to 5 := 0;
    signal tx_done  : std_logic := '0';

    signal rx_index : integer range 0 to 5 := 0;
    signal rx_done  : std_logic := '0';

    signal axis_valid_reg : std_logic := '0';

    signal led_r_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal led_g_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal led_b_reg : std_logic_vector(7 downto 0) := (others => '0');


    signal x_low   : std_logic_vector(7 downto 0) := (others => '0');
    signal x_high  : std_logic_vector(7 downto 0) := (others => '0');

    signal y_low   : std_logic_vector(7 downto 0) := (others => '0');
    signal y_high  : std_logic_vector(7 downto 0) := (others => '0');

    signal buttons : std_logic_vector(7 downto 0) := (others => '0');

begin


    m_axis_tvalid <= axis_valid_reg;

    process(tx_index, led_r_reg, led_g_reg, led_b_reg)
    begin

        case tx_index is

            when 0 =>
                m_axis_tdata <= HEADER;

            when 1 =>
                m_axis_tdata <= led_r_reg;

            when 2 =>
                m_axis_tdata <= led_g_reg;

            when 3 =>
                m_axis_tdata <= led_b_reg;

            when 4 =>
                m_axis_tdata <= x"00";

            when others =>
                m_axis_tdata <= x"00";

        end case;

    end process;

    process(aclk)
    begin

        if rising_edge(aclk) then

            if aresetn = '0' then

                state           <= WAIT_DELAY;

                delay_counter   <= 0;
                exchange_counter <= 0;

                tx_index        <= 0;
                rx_index        <= 0;

                tx_done         <= '0';
                rx_done         <= '0';

                axis_valid_reg  <= '0';

                led_r_reg       <= (others => '0');
                led_g_reg       <= (others => '0');
                led_b_reg       <= (others => '0');

                x_low           <= (others => '0');
                x_high          <= (others => '0');

                y_low           <= (others => '0');
                y_high          <= (others => '0');

                buttons         <= (others => '0');

                jstk_x          <= std_logic_vector(to_unsigned(512, 10));
                jstk_y          <= std_logic_vector(to_unsigned(512, 10));

                btn_jstk        <= '0';
                btn_trigger     <= '0';

            else

                case state is

                    when WAIT_DELAY =>
                        exchange_counter <= 0;

                        axis_valid_reg <= '0';

                        tx_done <= '0';
                        rx_done <= '0';

                        tx_index <= 0;
                        rx_index <= 0;

                        if delay_counter < DELAY_CYCLES - 1 then

                            delay_counter <= delay_counter + 1;

                        else

                            delay_counter <= 0;


                            led_r_reg <= led_r;
                            led_g_reg <= led_g;
                            led_b_reg <= led_b;

                            axis_valid_reg <= '1';

                            state <= EXCHANGE;

                        end if;
                            
                    when EXCHANGE =>

                        if axis_valid_reg = '1' and m_axis_tready = '1' then
                            if tx_index = 4 then
                                tx_done        <= '1';
                                axis_valid_reg <= '0';
                                tx_index       <= 5;
                            else
                                tx_index <= tx_index + 1;
                            end if;
                        end if;

                        if s_axis_tvalid = '1' then

                       
                            case rx_index is

                                when 0 =>
                                    x_low    <= s_axis_tdata;
                                    rx_index <= 1;

                                when 1 =>
                                    x_high   <= s_axis_tdata;
                                    rx_index <= 2;

                                when 2 =>
                                    y_low    <= s_axis_tdata;
                                    rx_index <= 3;

                                when 3 =>
                                    y_high   <= s_axis_tdata;
                                    rx_index <= 4;

                                when 4 =>
                                    buttons  <= s_axis_tdata;
                                    rx_done  <= '1';
                                    rx_index <= 5;

                                when others =>
                                    null;

                            end case;
                        end if;

                        if tx_done = '1' and rx_done = '1' then
                            state <= UPDATE_OUTPUTS;
                        elsif exchange_counter = EXCHANGE_LIMIT - 1 then
                            -- A broken SPI exchange must not reuse a partial response.
                            -- Deassert valid and require system reset before restarting.
                            axis_valid_reg <= '0';
                            state <= LINK_FAULT;
                        else
                            exchange_counter <= exchange_counter + 1;
                        end if;

                    when UPDATE_OUTPUTS =>

                        jstk_x <= x_high(1 downto 0) & x_low;
                        jstk_y <= y_high(1 downto 0) & y_low;

                        btn_jstk    <= buttons(0);
                        btn_trigger <= buttons(1);


                        state <= WAIT_DELAY;

                    when LINK_FAULT =>
                        axis_valid_reg <= '0';
                    when others =>
                        state <= WAIT_DELAY;

                end case;

            end if;

        end if;

    end process;

end architecture rtl;
