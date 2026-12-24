library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity float_compressor_tb is
end entity float_compressor_tb;

architecture tb of float_compressor_tb is

    constant CLK_PERIOD      : time    := 10 ns;
    constant CHANNEL_LENGHT  : integer := 24;
    constant OUTPUT_LENGHT   : integer := 16;
    constant EXPONENT_LENGTH : integer := 4;

    signal clk  : std_logic := '0';
    signal rstn : std_logic := '0';

    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tdata  : std_logic_vector(CHANNEL_LENGHT - 1 downto 0) := (others => '0');
    signal s_axis_tlast  : std_logic := '0';
    signal s_axis_tready : std_logic;

    signal m_axis_tvalid : std_logic;
    signal m_axis_tdata  : std_logic_vector(OUTPUT_LENGHT - 1 downto 0);
    signal m_axis_tlast  : std_logic;
    signal m_axis_tready : std_logic := '1';

    procedure send_and_check (
        signal input_data  : out std_logic_vector(CHANNEL_LENGHT - 1 downto 0);
        signal input_valid : out std_logic;
        signal input_last  : out std_logic;

        constant sample_value    : in integer;
        constant sample_last     : in std_logic;
        constant expected_output : in std_logic_vector(OUTPUT_LENGHT - 1 downto 0);
        constant test_name       : in string
    ) is
    begin
        wait until rising_edge(clk);

        input_data  <= std_logic_vector(to_signed(sample_value, CHANNEL_LENGHT));
        input_last  <= sample_last;
        input_valid <= '1';

        wait until rising_edge(clk);

        input_valid <= '0';
        input_last  <= '0';

        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report test_name & " FAILED: m_axis_tvalid is not 1"
            severity error;

        assert m_axis_tdata = expected_output
            report test_name & " FAILED: compressed output mismatch"
            severity error;

        assert m_axis_tlast = sample_last
            report test_name & " FAILED: TLAST mismatch"
            severity error;

        wait until rising_edge(clk);
        wait for 1 ns;
    end procedure;

begin

    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.float_compressor
        generic map (
            CHANNEL_LENGHT  => CHANNEL_LENGHT,
            OUTPUT_LENGHT   => OUTPUT_LENGHT,
            EXPONENT_LENGTH => EXPONENT_LENGTH
        )
        port map (
            aclk    => clk,
            aresetn => rstn,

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
        rstn <= '0';
        m_axis_tready <= '1';

        wait for 5 * CLK_PERIOD;

        rstn <= '1';
        wait until rising_edge(clk);

        ----------------------------------------------------------------
        -- TEST 1: zero
        -- Expected:
        -- sign = 0, exponent = 0, mantissa = 0
        -- output = 0x0000
        ----------------------------------------------------------------
        send_and_check(
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            0,
            '0',
            x"0000",
            "TEST 1 ZERO"
        );

        ----------------------------------------------------------------
        -- TEST 2: +2047
        -- Positive number smaller than 2^11.
        -- Expected:
        -- sign = 0, exponent = 0, mantissa = 2047
        -- output = 0x07FF
        ----------------------------------------------------------------
        send_and_check(
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            2047,
            '0',
            x"07FF",
            "TEST 2 POSITIVE 2047"
        );

        ----------------------------------------------------------------
        -- TEST 3: +2049
        -- Expected:
        -- sign = 0, exponent = 1, mantissa = 1
        -- output = 0x0801
        ----------------------------------------------------------------
        send_and_check(
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            2049,
            '0',
            x"0801",
            "TEST 3 POSITIVE 2049"
        );

        ----------------------------------------------------------------
        -- TEST 4: +1419861
        -- From project slides:
        -- exponent = 10
        -- mantissa = 725
        -- output = 0x52D5
        ----------------------------------------------------------------
        send_and_check(
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            1419861,
            '0',
            x"52D5",
            "TEST 4 POSITIVE 1419861"
        );

        ----------------------------------------------------------------
        -- TEST 5: -1419861
        -- Same magnitude as previous test, sign = 1.
        -- output = 0xD2D5
        ----------------------------------------------------------------
        send_and_check(
            s_axis_tdata,
            s_axis_tvalid,
            s_axis_tlast,
            -1419861,
            '1',
            x"D2D5",
            "TEST 5 NEGATIVE 1419861"
        );

        ----------------------------------------------------------------
        -- TEST 6: backpressure
        -- If m_axis_tready = 0 and output is already valid,
        -- s_axis_tready must go to 0.
        ----------------------------------------------------------------
        wait until rising_edge(clk);

        m_axis_tready <= '0';

        s_axis_tdata  <= std_logic_vector(to_signed(2047, CHANNEL_LENGHT));
        s_axis_tlast  <= '0';
        s_axis_tvalid <= '1';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 6 FAILED: m_axis_tvalid should remain 1 during backpressure"
            severity error;

        assert s_axis_tready = '0'
            report "TEST 6 FAILED: s_axis_tready should be 0 during backpressure"
            severity error;

        m_axis_tready <= '1';
        s_axis_tvalid <= '0';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert s_axis_tready = '1'
            report "TEST 6 FAILED: s_axis_tready should return to 1"
            severity error;

        ----------------------------------------------------------------
        -- End simulation
        ----------------------------------------------------------------
        report "All float_compressor tests completed successfully."
            severity note;

        std.env.stop;
        wait;

    end process stimulus;

end architecture tb;
