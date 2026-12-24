library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity output_sel_tb is
end entity output_sel_tb;

architecture tb of output_sel_tb is

    constant CLK_PERIOD  : time := 10 ns;
    constant TDATA_WIDTH : positive := 24;
    constant LED_WIDTH   : positive := 8;

    signal aclk    : std_logic := '0';
    signal aresetn : std_logic := '0';

    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tdata  : std_logic_vector(TDATA_WIDTH - 1 downto 0) := (others => '0');
    signal s_axis_tlast  : std_logic := '0';
    signal s_axis_tready : std_logic;

    signal m_axis_tvalid : std_logic;
    signal m_axis_tdata  : std_logic_vector(TDATA_WIDTH - 1 downto 0);
    signal m_axis_tlast  : std_logic;
    signal m_axis_tready : std_logic := '1';

    signal toggle : std_logic := '0';

    signal led_r : std_logic_vector(LED_WIDTH - 1 downto 0);
    signal led_g : std_logic_vector(LED_WIDTH - 1 downto 0);
    signal led_b : std_logic_vector(LED_WIDTH - 1 downto 0);

begin

    aclk <= not aclk after CLK_PERIOD / 2;

    dut : entity work.output_sel
        generic map (
            TDATA_WIDTH  => TDATA_WIDTH,
            LED_WIDTH    => LED_WIDTH,
            HIGHER_BOUND => 2**23 - 1,
            LOWER_BOUND  => -2**23
        )
        port map (
            aclk    => aclk,
            aresetn => aresetn,

            s_axis_tvalid => s_axis_tvalid,
            s_axis_tdata  => s_axis_tdata,
            s_axis_tlast  => s_axis_tlast,
            s_axis_tready => s_axis_tready,

            m_axis_tvalid => m_axis_tvalid,
            m_axis_tdata  => m_axis_tdata,
            m_axis_tlast  => m_axis_tlast,
            m_axis_tready => m_axis_tready,

            toggle => toggle,

            led_r => led_r,
            led_g => led_g,
            led_b => led_b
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
        -- TEST 1: default state l_r
        -- Input stereo pair:
        -- LEFT  = 100
        -- RIGHT = 1000
        -- Expected output:
        -- LEFT  = 100
        -- RIGHT = 1000
        -- LED = white FF FF FF
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(1000, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 1 FAILED: first output valid missing"
            severity error;

        assert m_axis_tlast = '0'
            report "TEST 1 FAILED: first output should be LEFT"
            severity error;

        assert signed(m_axis_tdata) = to_signed(100, TDATA_WIDTH)
            report "TEST 1 FAILED: LEFT output mismatch"
            severity error;

        assert led_r = x"FF" and led_g = x"FF" and led_b = x"FF"
            report "TEST 1 FAILED: LED should be white"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 1 FAILED: second output valid missing"
            severity error;

        assert m_axis_tlast = '1'
            report "TEST 1 FAILED: second output should be RIGHT"
            severity error;

        assert signed(m_axis_tdata) = to_signed(1000, TDATA_WIDTH)
            report "TEST 1 FAILED: RIGHT output mismatch"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to mute
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 2: mute
        -- Expected LEFT = 0, RIGHT = 0
        -- LED = yellow FF FF 00
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(1000, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(0, TDATA_WIDTH)
            report "TEST 2 FAILED: mute LEFT should be 0"
            severity error;

        assert led_r = x"FF" and led_g = x"FF" and led_b = x"00"
            report "TEST 2 FAILED: LED should be yellow"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(0, TDATA_WIDTH)
            report "TEST 2 FAILED: mute RIGHT should be 0"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to l_l
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 3: l_l
        -- Expected LEFT = left, RIGHT = left
        -- LED = magenta FF 00 FF
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(123, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(999, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(123, TDATA_WIDTH)
            report "TEST 3 FAILED: LEFT should be original LEFT"
            severity error;

        assert led_r = x"FF" and led_g = x"00" and led_b = x"FF"
            report "TEST 3 FAILED: LED should be magenta"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(123, TDATA_WIDTH)
            report "TEST 3 FAILED: RIGHT should equal LEFT"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to r_r
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 4: r_r
        -- Expected LEFT = right, RIGHT = right
        -- LED = red FF 00 00
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(111, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(777, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(777, TDATA_WIDTH)
            report "TEST 4 FAILED: LEFT should equal RIGHT"
            severity error;

        assert led_r = x"FF" and led_g = x"00" and led_b = x"00"
            report "TEST 4 FAILED: LED should be red"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(777, TDATA_WIDTH)
            report "TEST 4 FAILED: RIGHT should be original RIGHT"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to lpr_lpr
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 5: lpr_lpr
        -- Expected both = left + right
        -- LED = cyan 00 FF FF
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(50, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(150, TDATA_WIDTH)
            report "TEST 5 FAILED: LEFT should be L+R"
            severity error;

        assert led_r = x"00" and led_g = x"FF" and led_b = x"FF"
            report "TEST 5 FAILED: LED should be cyan"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(150, TDATA_WIDTH)
            report "TEST 5 FAILED: RIGHT should be L+R"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to lmr_lmr
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 6: lmr_lmr
        -- Expected both = left - right
        -- LED = green 00 FF 00
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(50, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(50, TDATA_WIDTH)
            report "TEST 6 FAILED: LEFT should be L-R"
            severity error;

        assert led_r = x"00" and led_g = x"FF" and led_b = x"00"
            report "TEST 6 FAILED: LED should be green"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(50, TDATA_WIDTH)
            report "TEST 6 FAILED: RIGHT should be L-R"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to lpr_lmr
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 7: lpr_lmr
        -- Expected LEFT = L+R, RIGHT = L-R
        -- LED = blue 00 00 FF
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(50, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(150, TDATA_WIDTH)
            report "TEST 7 FAILED: LEFT should be L+R"
            severity error;

        assert led_r = x"00" and led_g = x"00" and led_b = x"FF"
            report "TEST 7 FAILED: LED should be blue"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(50, TDATA_WIDTH)
            report "TEST 7 FAILED: RIGHT should be L-R"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- Toggle to lmr_lpr
        ----------------------------------------------------------------
        toggle <= '1';
        wait until rising_edge(aclk);
        toggle <= '0';
        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 8: lmr_lpr
        -- Expected LEFT = L-R, RIGHT = L+R
        -- LED = off 00 00 00
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(100, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(50, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(50, TDATA_WIDTH)
            report "TEST 8 FAILED: LEFT should be L-R"
            severity error;

        assert led_r = x"00" and led_g = x"00" and led_b = x"00"
            report "TEST 8 FAILED: LED should be off"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(150, TDATA_WIDTH)
            report "TEST 8 FAILED: RIGHT should be L+R"
            severity error;

        wait until rising_edge(aclk);

        ----------------------------------------------------------------
        -- TEST 9: saturation in lmr_lpr
        -- LEFT = 7_000_000
        -- RIGHT = 7_000_000
        -- L-R = 0
        -- L+R saturates to +8_388_607
        ----------------------------------------------------------------
        s_axis_tdata  <= std_logic_vector(to_signed(7000000, TDATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';

        wait until rising_edge(aclk);

        s_axis_tdata  <= std_logic_vector(to_signed(7000000, TDATA_WIDTH));
        s_axis_tlast  <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(aclk);
        s_axis_tvalid <= '0';
        s_axis_tlast  <= '0';

        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(0, TDATA_WIDTH)
            report "TEST 9 FAILED: LEFT should be L-R = 0"
            severity error;

        wait until rising_edge(aclk);
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(8388607, TDATA_WIDTH)
            report "TEST 9 FAILED: RIGHT should saturate to +8388607"
            severity error;

        ----------------------------------------------------------------
        -- End simulation
        ----------------------------------------------------------------
        report "All output_sel tests completed successfully."
            severity note;

        std.env.stop;
        wait;

    end process;

end architecture tb;
