library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Requires the separately authorized delay primitive; test bypass protocol only.
entity reverb_tb is end;
architecture tb of reverb_tb is
    signal clk, rstn, sv, sl, mr, sr, mv, ml : std_logic := '0';
    signal sd, md : std_logic_vector(23 downto 0) := (others=>'0');
begin
    clk <= not clk after 5 ns;
    dut: entity work.reverb port map (
        aclk=>clk, aresetn=>rstn, enable_reverb=>'0', delay_in=>(others=>'0'), gain_in=>(others=>'0'),
        s_axis_tvalid=>sv, s_axis_tlast=>sl,s_axis_tready=>sr,s_axis_tdata=>sd,
        m_axis_tvalid=>mv,m_axis_tlast=>ml,m_axis_tready=>mr,m_axis_tdata=>md);
    process
    begin
        wait for 20 ns; rstn<='1'; sd<=x"FEDCBA"; sl<='1'; sv<='1';
        wait until rising_edge(clk); wait for 1 ns;
        sv<='0';
        assert mv='1' and md=x"FEDCBA" and ml='1' severity error;
        wait for 20 ns;
        assert mv='1' and md=x"FEDCBA" and ml='1' severity error;
        mr<='1'; wait until rising_edge(clk); wait for 1 ns;
        assert mv='0' severity error;
        report "Reverb bypass test completed successfully." severity note;
        std.env.stop; wait;
    end process;
end;
