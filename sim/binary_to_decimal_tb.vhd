library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity binary_to_decimal_tb is
end entity binary_to_decimal_tb;

architecture tb of binary_to_decimal_tb is

    constant CLK_PERIOD  : time := 10 ns;
    constant INPUT_WIDTH : integer := 7;

    signal clk       : std_logic := '0';
    signal binary_in : std_logic_vector(INPUT_WIDTH - 1 downto 0) := (others => '0');

    signal tens : std_logic_vector(3 downto 0);
    signal unit : std_logic_vector(3 downto 0);

begin

    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.binary_to_decimal
        generic map (
            INPUT_WIDTH => INPUT_WIDTH
        )
        port map (
            clk       => clk,
            binary_in => binary_in,
            tens      => tens,
            unit      => unit
        );

    stimulus : process
    begin
        -- 0 -> 00
        binary_in <= std_logic_vector(to_unsigned(0, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"0" and unit = x"0"
            report "TEST 1 FAILED: 0 should become 00"
            severity error;

        -- 5 -> 05
        binary_in <= std_logic_vector(to_unsigned(5, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"0" and unit = x"5"
            report "TEST 2 FAILED: 5 should become 05"
            severity error;

        -- 9 -> 09
        binary_in <= std_logic_vector(to_unsigned(9, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"0" and unit = x"9"
            report "TEST 3 FAILED: 9 should become 09"
            severity error;

        -- 10 -> 10
        binary_in <= std_logic_vector(to_unsigned(10, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"1" and unit = x"0"
            report "TEST 4 FAILED: 10 should become 10"
            severity error;

        -- 42 -> 42
        binary_in <= std_logic_vector(to_unsigned(42, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"4" and unit = x"2"
            report "TEST 5 FAILED: 42 should become 42"
            severity error;

        -- 59 -> 59
        binary_in <= std_logic_vector(to_unsigned(59, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"5" and unit = x"9"
            report "TEST 6 FAILED: 59 should become 59"
            severity error;

        -- 60 -> 60
        binary_in <= std_logic_vector(to_unsigned(60, INPUT_WIDTH));
        wait until rising_edge(clk);
        wait for 1 ns;

        assert tens = x"6" and unit = x"0"
            report "TEST 7 FAILED: 60 should become 60"
            severity error;

        binary_in <= std_logic_vector(to_unsigned(127, INPUT_WIDTH));
        wait until rising_edge(clk); wait for 1 ns;
        assert tens = x"6" and unit = x"0" report "out-of-range value must clamp at 60" severity error;
        report "All synchronous binary_to_decimal tests completed successfully."
            severity note;

        std.env.stop;
        wait;
    end process;

end architecture tb;
