library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_driver_4_7seg is
end tb_driver_4_7seg;

architecture sim of tb_driver_4_7seg is

    constant CLK_PERIOD_NS : integer := 10;
    constant CLK_PERIOD    : time := CLK_PERIOD_NS * 1 ns;

    signal clk    : std_logic := '0';
    signal resetn : std_logic := '0';

    signal num1, num2, num3, num4 : std_logic_vector(3 downto 0);

    signal an  : std_logic_vector(3 downto 0);
    signal seg : std_logic_vector(0 to 6);
    signal dp  : std_logic;

begin

    uut : entity work.driver_4_7seg
        generic map(
            mux_time_ms     => 1,
            clock_period_ns => CLK_PERIOD_NS
        )
        port map(
            clk    => clk,
            resetn => resetn,

            num1 => num1,
            num2 => num2,
            num3 => num3,
            num4 => num4,

            an  => an,
            seg => seg,
            dp  => dp
        );

    clk <= not clk after CLK_PERIOD / 2;

    stimulus : process
    begin
        num1 <= x"1"; num2 <= x"2"; num3 <= x"3"; num4 <= x"4";
        resetn <= '0';
        wait for 100 ns;
        resetn <= '1';
        wait for 50 ns;
        assert dp = '1' and an = "1110" and seg = "1001111" severity error;
        wait until an = "1101"; wait for 1 ns;
        assert seg = "0010010" severity error;
        wait until an = "1011"; wait for 1 ns;
        assert seg = "0000110" severity error;
        wait until an = "0111"; wait for 1 ns;
        assert seg = "1001100" severity error;
        report "All display tests completed successfully." severity note;
        std.env.stop;
        wait;
    end process;
end sim;
