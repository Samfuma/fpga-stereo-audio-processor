library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity depacketizer_tb is
end entity depacketizer_tb;

architecture tb of depacketizer_tb is

    constant CLK_PERIOD  : time    := 10 ns;
    constant CLK_FREQ_HZ : integer := 10;

    signal clk    : std_logic := '0';
    signal rstn   : std_logic := '0';

    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tdata  : std_logic_vector(7 downto 0) := (others => '0');
    signal s_axis_tready : std_logic;

    signal send_audio        : std_logic;
    signal remaining_minutes : std_logic_vector(6 downto 0);
    signal remaining_seconds : std_logic_vector(6 downto 0);

    procedure send_byte (
        signal tdata  : out std_logic_vector(7 downto 0);
        signal tvalid : out std_logic;
        constant value : in std_logic_vector(7 downto 0)
    ) is
    begin
        wait until rising_edge(clk);

        tdata  <= value;
        tvalid <= '1';

        wait until rising_edge(clk);

        tvalid <= '0';
    end procedure send_byte;

begin

    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.depacketizer
        generic map (
            TDATA_WIDTH => 8,
            CLK_FREQ_HZ => CLK_FREQ_HZ
        )
        port map (
            aclk    => clk,
            aresetn => rstn,

            s_axis_tvalid => s_axis_tvalid,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tready => s_axis_tready,

            send_audio        => send_audio,
            remaining_minutes => remaining_minutes,
            remaining_seconds => remaining_seconds
        );

    stimulus : process
    begin
        ------------------------------------------------------------------------
        -- Reset
        ------------------------------------------------------------------------
        rstn <= '0';
        s_axis_tvalid <= '0';
        s_axis_tdata  <= (others => '0');

        wait for 5 * CLK_PERIOD;

        rstn <= '1';

        wait until rising_edge(clk);

        ------------------------------------------------------------------------
        -- Test 1: valid start packet 00:02
        -- Packet = 0x69 0x00 0x02 0x42
        ------------------------------------------------------------------------
        send_byte(s_axis_tdata, s_axis_tvalid, x"69");
        send_byte(s_axis_tdata, s_axis_tvalid, x"00");
        send_byte(s_axis_tdata, s_axis_tvalid, x"02");
        send_byte(s_axis_tdata, s_axis_tvalid, x"42");

        wait until rising_edge(clk);
        wait for 1 ns;

        assert send_audio = '1'
            report "TEST 1 FAILED: send_audio did not start"
            severity error;

        assert remaining_minutes = std_logic_vector(to_unsigned(0, 7))
            report "TEST 1 FAILED: remaining_minutes should be 0"
            severity error;

        assert remaining_seconds = std_logic_vector(to_unsigned(2, 7))
            report "TEST 1 FAILED: remaining_seconds should be 2"
            severity error;

        ------------------------------------------------------------------------
        -- Test 2: wait until countdown expires
        -- CLK_FREQ_HZ = 10, therefore 2 seconds = about 20 clock cycles.
        ------------------------------------------------------------------------
        wait for 25 * CLK_PERIOD;

        assert send_audio = '0'
            report "TEST 2 FAILED: send_audio did not stop after countdown"
            severity error;

        assert remaining_minutes = std_logic_vector(to_unsigned(0, 7))
            report "TEST 2 FAILED: remaining_minutes should be 0 after countdown"
            severity error;

        assert remaining_seconds = std_logic_vector(to_unsigned(0, 7))
            report "TEST 2 FAILED: remaining_seconds should be 0 after countdown"
            severity error;

        ------------------------------------------------------------------------
        -- End simulation
        ------------------------------------------------------------------------
        -- One second ends on the tenth edge, with no extra second at zero.
        send_byte(s_axis_tdata, s_axis_tvalid, x"69");
        send_byte(s_axis_tdata, s_axis_tvalid, x"00");
        send_byte(s_axis_tdata, s_axis_tvalid, x"01");
        send_byte(s_axis_tdata, s_axis_tvalid, x"42");
        wait for 1 ns;
        assert send_audio = '1' severity error;
        for i in 1 to 9 loop
            wait until rising_edge(clk); wait for 1 ns;
            assert send_audio = '1' severity error;
        end loop;
        wait until rising_edge(clk); wait for 1 ns;
        assert send_audio = '0' severity error;
        -- Start, stop explicitly, then start again.
        send_byte(s_axis_tdata, s_axis_tvalid, x"69");
        send_byte(s_axis_tdata, s_axis_tvalid, x"01");
        send_byte(s_axis_tdata, s_axis_tvalid, x"00");
        send_byte(s_axis_tdata, s_axis_tvalid, x"42");
        wait for 1 ns;
        assert send_audio = '1' and unsigned(remaining_minutes) = 1 severity error;
        send_byte(s_axis_tdata, s_axis_tvalid, x"69");
        send_byte(s_axis_tdata, s_axis_tvalid, x"00");
        send_byte(s_axis_tdata, s_axis_tvalid, x"00");
        send_byte(s_axis_tdata, s_axis_tvalid, x"42");
        wait for 1 ns;
        assert send_audio = '0' and unsigned(remaining_minutes) = 0 and unsigned(remaining_seconds) = 0 severity error;
        report "All depacketizer tests completed successfully."
            severity note;

        std.env.stop;
        wait;

    end process stimulus;

end architecture tb;
