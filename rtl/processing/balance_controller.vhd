library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity balance_controller is
    generic (
        DATA_WIDTH : integer := 24;
        JSTK_WIDTH : integer := 10;
        N          : integer := 6
    );
    port (
        aclk    : in std_logic;
        aresetn : in std_logic;

        balance_in : in std_logic_vector(JSTK_WIDTH - 1 downto 0);

        s_axis_tvalid : in  std_logic;
        s_axis_tdata  : in  std_logic_vector(DATA_WIDTH - 1 downto 0);
        s_axis_tlast  : in  std_logic;
        s_axis_tready : out std_logic;

        m_axis_tvalid : out std_logic;
        m_axis_tdata  : out std_logic_vector(DATA_WIDTH - 1 downto 0);
        m_axis_tlast  : out std_logic;
        m_axis_tready : in  std_logic
    );
end entity balance_controller;

architecture rtl of balance_controller is

    constant CENTER_BIN : integer := 2 ** (JSTK_WIDTH - N - 1);

    signal out_valid : std_logic := '0';
    signal out_data  : std_logic_vector(DATA_WIDTH - 1 downto 0) := (others => '0');
    signal out_last  : std_logic := '0';

    function attenuate_sample (
        sample    : signed(DATA_WIDTH - 1 downto 0);
        shift_val : integer
    ) return signed is
        variable result : signed(DATA_WIDTH - 1 downto 0);
    begin
        case shift_val is
            when 0 =>
                result := sample;

            when 1 =>
                result := shift_right(sample, 1);

            when 2 =>
                result := shift_right(sample, 2);

            when 3 =>
                result := shift_right(sample, 3);

            when 4 =>
                result := shift_right(sample, 4);

            when 5 =>
                result := shift_right(sample, 5);

            when 6 =>
                result := shift_right(sample, 6);

            when others =>
                result := shift_right(sample, 7);
        end case;

        return result;
    end function;

begin

    assert DATA_WIDTH = 24 and JSTK_WIDTH = 10 and N = 6
        report "Supported balance configuration is 24-bit audio and 10-bit joystick" severity failure;

    s_axis_tready <= (not out_valid) or m_axis_tready;

    m_axis_tvalid <= out_valid;
    m_axis_tdata  <= out_data;
    m_axis_tlast  <= out_last;

    process (aclk)
        variable input_sample  : signed(DATA_WIDTH - 1 downto 0);
        variable output_sample : signed(DATA_WIDTH - 1 downto 0);

        variable balance_bin : integer range 0 to (2 ** (JSTK_WIDTH - N)) - 1;
        variable shift_value : integer range 0 to CENTER_BIN;
    begin
        if rising_edge(aclk) then

            if aresetn = '0' then
                out_valid <= '0';
                out_data  <= (others => '0');
                out_last  <= '0';

            else

                if s_axis_tvalid = '1' and ((not out_valid) or m_axis_tready) = '1' then

                    input_sample  := signed(s_axis_tdata);
                    output_sample := input_sample;


                    balance_bin := to_integer(unsigned(balance_in(JSTK_WIDTH - 1 downto N)));


                    if s_axis_tlast = '0' then

                        -- LEFT channel
                        if balance_bin > CENTER_BIN then
                            shift_value := balance_bin - CENTER_BIN;
                            output_sample := attenuate_sample(input_sample, shift_value);
                        end if;

                    else

                        -- RIGHT channel
                        if balance_bin < CENTER_BIN then
                            shift_value := CENTER_BIN - balance_bin;
                            output_sample := attenuate_sample(input_sample, shift_value);
                        end if;

                    end if;

                    out_data  <= std_logic_vector(output_sample);
                    out_last  <= s_axis_tlast;
                    out_valid <= '1';

                elsif m_axis_tready = '1' then
                    out_valid <= '0';
                end if;

            end if;

        end if;
    end process;

end architecture rtl;
