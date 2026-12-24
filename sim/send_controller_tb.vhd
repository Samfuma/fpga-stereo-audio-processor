library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity send_controller_tb is end;
architecture tb of send_controller_tb is
    signal clk, rstn, active, sv, sl, mr : std_logic := '0';
    signal sr, mv : std_logic;
    signal sd, md : std_logic_vector(15 downto 0) := (others => '0');
begin
    clk <= not clk after 5 ns;
    dut: entity work.send_controller port map (
        aclk=>clk, aresetn=>rstn, send_audio=>active,
        s_axis_tvalid=>sv, s_axis_tdata=>sd, s_axis_tlast=>sl, s_axis_tready=>sr,
        m_axis_tvalid=>mv, m_axis_tdata=>md, m_axis_tready=>mr);
    process
        procedure sample(d : natural; last : std_logic) is
        begin
            wait until falling_edge(clk);
            sd <= std_logic_vector(to_unsigned(d,16)); sl <= last; sv <= '1';
            wait until rising_edge(clk) and sr = '1';
            wait until falling_edge(clk); sv <= '0';
        end;
    begin
        wait for 20 ns; rstn <= '1'; active <= '1';
        sample(11,'0');
        active <= '0'; wait for 20 ns; active <= '1';
        sample(22,'1'); wait for 1 ns;
        assert mv = '0' report "Stale left sample reused after stop" severity error;
        sample(33,'0'); sample(44,'1'); wait for 1 ns;
        assert mv = '1' and unsigned(md)=33 severity error;
        wait for 20 ns; assert mv = '1' and unsigned(md)=33 severity error;
        mr <= '1'; wait until rising_edge(clk); wait for 1 ns;
        assert mv = '1' and unsigned(md)=44 severity error;
        wait until rising_edge(clk); wait for 1 ns;
        assert mv = '0' severity error;
        report "All send controller tests completed successfully." severity note;
        std.env.stop; wait;
    end process;
end;
