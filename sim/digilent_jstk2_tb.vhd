
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_digilent_jstk2 is
end tb_digilent_jstk2;

architecture Behavioral of tb_digilent_jstk2 is

    --------------------------------------------------------------------
    -- DUT SIGNALS
    --------------------------------------------------------------------

    signal aclk           : std_logic := '0';
    signal aresetn        : std_logic := '0';

    signal m_axis_tvalid  : std_logic;
    signal m_axis_tdata   : std_logic_vector(7 downto 0);
    signal m_axis_tready  : std_logic := '1';

    signal s_axis_tvalid  : std_logic := '0';
    signal s_axis_tdata   : std_logic_vector(7 downto 0) := (others => '0');

    signal jstk_x         : std_logic_vector(9 downto 0);
    signal jstk_y         : std_logic_vector(9 downto 0);
    signal btn_jstk       : std_logic;
    signal btn_trigger    : std_logic;

    signal led_r          : std_logic_vector(7 downto 0) := x"FF";
    signal led_g          : std_logic_vector(7 downto 0) := x"00";
    signal led_b          : std_logic_vector(7 downto 0) := x"AA";

    constant CLK_PERIOD : time := 10 ns;

begin

    --------------------------------------------------------------------
    -- CLOCK GENERATION
    --------------------------------------------------------------------

    aclk <= not aclk after CLK_PERIOD/2;

    --------------------------------------------------------------------
    -- DUT
    --------------------------------------------------------------------

    DUT : entity work.digilent_jstk2
        generic map (DELAY_US => 1, CLKFREQ => 100000000, SPI_SCLKFREQ => 1000000)
        port map (
            aclk => aclk, aresetn => aresetn,
            m_axis_tvalid => m_axis_tvalid, m_axis_tdata => m_axis_tdata,
            m_axis_tready => m_axis_tready,
            s_axis_tvalid => s_axis_tvalid, s_axis_tdata => s_axis_tdata,
            jstk_x => jstk_x, jstk_y => jstk_y,
            btn_jstk => btn_jstk, btn_trigger => btn_trigger,
            led_r => led_r, led_g => led_g, led_b => led_b
        );
    stimulus : process
        type bytes_t is array(0 to 4) of std_logic_vector(7 downto 0);
        constant tx : bytes_t := (x"84", x"FF", x"00", x"AA", x"00");
        constant rx : bytes_t := (x"34", x"01", x"78", x"02", x"03");
    begin
        m_axis_tready <= '0';
        aresetn <= '0';
        wait for 100 ns;
        aresetn <= '1';
        wait until m_axis_tvalid = '1';
        for i in tx'range loop
            wait until falling_edge(aclk);
            assert m_axis_tvalid = '1' and m_axis_tdata = tx(i)
                report "Incorrect outgoing SPI byte" severity error;
            wait until rising_edge(aclk);
            wait until falling_edge(aclk);
            assert m_axis_tvalid = '1' and m_axis_tdata = tx(i)
                report "TX changed while stalled" severity error;
            m_axis_tready <= '1';
            wait until rising_edge(aclk);
            wait until falling_edge(aclk);
            m_axis_tready <= '0';
        end loop;
        assert m_axis_tvalid = '0' report "TX did not stop after five bytes" severity error;
        for i in rx'range loop
            s_axis_tdata <= rx(i); s_axis_tvalid <= '1';
            wait until rising_edge(aclk);
            wait until falling_edge(aclk);
            s_axis_tvalid <= '0';
            wait until rising_edge(aclk);
            wait until falling_edge(aclk);
        end loop;
        wait for 30 ns;
        assert unsigned(jstk_x) = 308 and unsigned(jstk_y) = 632
            report "Incorrect joystick coordinates" severity error;
        assert btn_jstk = '1' and btn_trigger = '1' severity error;
        report "All joystick tests completed successfully." severity note;
        std.env.stop;
        wait;
    end process;
    watchdog : process
    begin
        wait for 1 ms;
        assert false report "Joystick test timed out" severity failure;
    end process;
end Behavioral;
