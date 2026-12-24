library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity effect_selector_tb is end;
architecture tb of effect_selector_tb is
    signal clk, rstn, mode_sel : std_logic := '0';
    signal x,y,volume,balance,gain,delay_value : std_logic_vector(9 downto 0) := (others=>'0');
begin
    clk <= not clk after 5 ns;
    dut: entity work.effect_selector port map (
        clk=>clk, resetn=>rstn, effect=>mode_sel, jstck_x=>x, jstck_y=>y,
        volume=>volume, balance=>balance, gain=>gain, delay=>delay_value);
    process
    begin
        wait for 20 ns;
        assert unsigned(volume)=512 and unsigned(balance)=512 severity error;
        rstn<='1'; x<=std_logic_vector(to_unsigned(700,10)); y<=std_logic_vector(to_unsigned(200,10));
        wait until rising_edge(clk); wait for 1 ns;
        assert unsigned(balance)=700 and unsigned(volume)=200 severity error;
        mode_sel<='1'; x<=std_logic_vector(to_unsigned(300,10)); y<=std_logic_vector(to_unsigned(400,10));
        wait until rising_edge(clk); wait for 1 ns;
        assert unsigned(gain)=300 and unsigned(delay_value)=400 severity error;
        assert unsigned(balance)=700 and unsigned(volume)=200 severity error;
        report "All effect selector tests completed successfully." severity note;
        std.env.stop; wait;
    end process;
end;
