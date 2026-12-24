library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity led_level_controller_tb is end;
architecture tb of led_level_controller_tb is
    signal clk, rstn, valid, last, ready : std_logic := '0';
    signal data : std_logic_vector(23 downto 0) := (others=>'0');
    signal led : std_logic_vector(15 downto 0);
begin
    clk <= not clk after 5 ns;
    dut: entity work.led_level_controller
        generic map (clock_period_ns=>100000, refresh_time_ms=>1)
        port map (aclk=>clk, aresetn=>rstn, led=>led, s_axis_tvalid=>valid,
            s_axis_tlast=>last, s_axis_tdata=>data, s_axis_tready=>ready);
    process
    begin
        wait for 20 ns; rstn<='1';
        data<=x"800000"; valid<='1'; last<='0';
        wait until rising_edge(clk); wait until falling_edge(clk);
        last<='1';
        wait until rising_edge(clk); wait until falling_edge(clk);
        valid<='0';
        wait for 200 ns;
        assert led=x"FFFF" report "Full-scale negative magnitude must light all LEDs" severity error;
        assert ready='1' severity error;
        report "All LED meter tests completed successfully." severity note;
        std.env.stop; wait;
    end process;
end;
