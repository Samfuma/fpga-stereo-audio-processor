library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity volume_controller_tb is
end entity volume_controller_tb;

architecture tb of volume_controller_tb is

    constant CLK_PERIOD : time := 10 ns;
    constant DATA_WIDTH : integer := 24;
    constant JSTK_WIDTH : integer := 10;
    constant N          : integer := 6;

    signal clk  : std_logic := '0';
    signal rstn : std_logic := '0';

    signal volume_in : std_logic_vector(JSTK_WIDTH - 1 downto 0) := (others => '0');

    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tdata  : std_logic_vector(DATA_WIDTH - 1 downto 0) := (others => '0');
    signal s_axis_tlast  : std_logic := '0';
    signal s_axis_tready : std_logic;

    signal m_axis_tvalid : std_logic;
    signal m_axis_tdata  : std_logic_vector(DATA_WIDTH - 1 downto 0);
    signal m_axis_tlast  : std_logic;
    signal m_axis_tready : std_logic := '1';

    procedure send_and_check (
        signal volume_sig : out std_logic_vector(JSTK_WIDTH - 1 downto 0);
        signal data_sig   : out std_logic_vector(DATA_WIDTH - 1 downto 0);
        signal valid_sig  : out std_logic;
        signal last_sig   : out std_logic;

        constant test_name       : in string;
        constant input_sample    : in integer;
        constant volume_value    : in integer;
        constant last_value      : in std_logic;
        constant expected_sample : in integer
    ) is
    begin
        wait until rising_edge(clk);

        volume_sig <= std_logic_vector(to_unsigned(volume_value, JSTK_WIDTH));
        data_sig   <= std_logic_vector(to_signed(input_sample, DATA_WIDTH));
        last_sig   <= last_value;
        valid_sig  <= '1';

        wait until rising_edge(clk);

        valid_sig <= '0';
        last_sig  <= '0';

        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report test_name & " FAILED: m_axis_tvalid not asserted"
            severity error;

        assert signed(m_axis_tdata) = to_signed(expected_sample, DATA_WIDTH)
            report test_name & " FAILED: wrong output sample"
            severity error;

        assert m_axis_tlast = last_value
            report test_name & " FAILED: TLAST mismatch"
            severity error;

        wait until rising_edge(clk);
        wait for 1 ns;
    end procedure;

begin

    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.volume_controller
        generic map (
            TDATA_WIDTH => DATA_WIDTH,
            VOLUME_WIDTH => JSTK_WIDTH,
            VOLUME_STEP_2 => N
        )
        port map (
            aclk    => clk,
            aresetn => rstn,

            volume => volume_in,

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
        rstn <= '0';
        m_axis_tready <= '1';

        wait for 5 * CLK_PERIOD;

        rstn <= '1';
        wait until rising_edge(clk);

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 1 CENTER",
            1000,
            512,
            '0',
            1000
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 2 GAIN X2",
            1000,
            576,
            '0',
            2000
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 3 GAIN X4",
            1000,
            640,
            '0',
            4000
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 4 ATTENUATION DIV2",
            1000,
            448,
            '0',
            500
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 5 ATTENUATION DIV4",
            1000,
            384,
            '0',
            250
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 6 NEGATIVE GAIN",
            -1000,
            576,
            '0',
            -2000
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 7 POSITIVE SATURATION",
            5000000,
            576,
            '0',
            8388607
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 8 NEGATIVE SATURATION",
            -5000000,
            576,
            '0',
            -8388608
        );

        send_and_check(
            volume_in,
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            "TEST 9 TLAST",
            1234,
            512,
            '1',
            1234
        );

        ----------------------------------------------------------------
        -- TEST 10: backpressure
        ----------------------------------------------------------------
        wait until rising_edge(clk);

        volume_in     <= std_logic_vector(to_unsigned(512, JSTK_WIDTH));
        s_axis_tdata  <= std_logic_vector(to_signed(2222, DATA_WIDTH));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';
        m_axis_tready <= '0';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 10 FAILED: m_axis_tvalid should stay high during backpressure"
            severity error;

        assert s_axis_tready = '0'
            report "TEST 10 FAILED: s_axis_tready should be 0 during backpressure"
            severity error;

        m_axis_tready <= '1';
        s_axis_tvalid <= '0';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert s_axis_tready = '1'
            report "TEST 10 FAILED: s_axis_tready should return to 1"
            severity error;

        report "All volume_controller tests completed successfully."
            severity note;

        std.env.stop;
        wait;

    end process stimulus;

end architecture tb;
