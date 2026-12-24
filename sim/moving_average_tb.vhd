library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity moving_average_tb is
end entity moving_average_tb;

architecture tb of moving_average_tb is

    constant CLK_PERIOD     : time := 10 ns;
    constant LOG2_LEN       : integer := 2;
    constant CHANNEL_LENGHT : integer := 24;

    signal aclk    : std_logic := '0';
    signal aresetn : std_logic := '0';

    signal enable_filter : std_logic := '1';

    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tdata  : std_logic_vector(CHANNEL_LENGHT - 1 downto 0) := (others => '0');
    signal s_axis_tlast  : std_logic := '0';
    signal s_axis_tready : std_logic;

    signal m_axis_tvalid : std_logic;
    signal m_axis_tdata  : std_logic_vector(CHANNEL_LENGHT - 1 downto 0);
    signal m_axis_tlast  : std_logic;
    signal m_axis_tready : std_logic := '1';

begin

    aclk <= not aclk after CLK_PERIOD / 2;

    dut : entity work.moving_average
        generic map (
            LOG2_LEN       => LOG2_LEN,
            CHANNEL_LENGHT => CHANNEL_LENGHT
        )
        port map (
            aclk    => aclk,
            aresetn => aresetn,

            enable_filter => enable_filter,

            s_axis_tvalid => s_axis_tvalid,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tlast  => s_axis_tlast,
            s_axis_tready => s_axis_tready,

            m_axis_tvalid => m_axis_tvalid,
            m_axis_tdata  => m_axis_tdata,
            m_axis_tlast  => m_axis_tlast,
            m_axis_tready => m_axis_tready
        );

    stimulus : process
    begin
        ----------------------------------------------------------------
        -- Reset
        ----------------------------------------------------------------
        aresetn <= '0';
        wait for 5 * CLK_PERIOD;

        aresetn <= '1';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 1
        -- LEFT sample = 100, first left window:
        -- average = (100 + 0 + 0 + 0) / 4 = 25
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, CHANNEL_LENGHT));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(25, CHANNEL_LENGHT)
            report "TEST 1 FAILED: LEFT average should be 25"
            severity error;

        assert m_axis_tlast = '0'
            report "TEST 1 FAILED: TLAST should be 0"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 2
        -- RIGHT sample = 1000, first right window:
        -- average = (1000 + 0 + 0 + 0) / 4 = 250
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(1000, CHANNEL_LENGHT));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(250, CHANNEL_LENGHT)
            report "TEST 2 FAILED: RIGHT average should be 250"
            severity error;

        assert m_axis_tlast = '1'
            report "TEST 2 FAILED: TLAST should be 1"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 3
        -- LEFT second sample = 100.
        -- LEFT average = (100 + 100 + 0 + 0) / 4 = 50
        -- This proves RIGHT=1000 did not affect LEFT.
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, CHANNEL_LENGHT));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(50, CHANNEL_LENGHT)
            report "TEST 3 FAILED: LEFT average should be 50"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 4
        -- RIGHT second sample = 1000.
        -- RIGHT average = (1000 + 1000 + 0 + 0) / 4 = 500
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(1000, CHANNEL_LENGHT));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(500, CHANNEL_LENGHT)
            report "TEST 4 FAILED: RIGHT average should be 500"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 5
        -- Disable filter.
        -- Output must pass through directly.
        -- Internal buffers still update.
        ----------------------------------------------------------------
        enable_filter <= '0';

        s_axis_tdata  <= std_logic_vector(to_signed(777, CHANNEL_LENGHT));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(777, CHANNEL_LENGHT)
            report "TEST 5 FAILED: pass-through failed"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 6
        -- Re-enable filter.
        -- LEFT buffer has been updated also while filter was disabled.
        ----------------------------------------------------------------
        enable_filter <= '1';

        s_axis_tdata  <= std_logic_vector(to_signed(100, CHANNEL_LENGHT));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 6 FAILED: m_axis_tvalid should be 1"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 7
        -- Backpressure
        ----------------------------------------------------------------
        m_axis_tready <= '0';

        s_axis_tdata  <= std_logic_vector(to_signed(300, CHANNEL_LENGHT));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 7 FAILED: m_axis_tvalid should remain high"
            severity error;

        assert s_axis_tready = '0'
            report "TEST 7 FAILED: s_axis_tready should be 0 during backpressure"
            severity error;

        m_axis_tready <= '1';
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert s_axis_tready = '1'
            report "TEST 7 FAILED: s_axis_tready should return high"
            severity error;

        report "All stereo moving_average tests completed successfully."
            severity note;

        std.env.stop;
        wait;
    end process;

end architecture tb;
