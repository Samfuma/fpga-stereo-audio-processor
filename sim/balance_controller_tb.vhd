library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity balance_controller_tb is
end entity;

architecture tb of balance_controller_tb is

    constant CLK_PERIOD : time := 10 ns;
    constant DATA_WIDTH : integer := 24;
    constant JSTK_WIDTH : integer := 10;
    constant N          : integer := 6;

    signal clk  : std_logic := '0';
    signal rstn : std_logic := '0';

    signal balance_in : std_logic_vector(JSTK_WIDTH - 1 downto 0) := (others => '0');

    signal s_axis_tvalid : std_logic := '0';
    signal s_axis_tdata  : std_logic_vector(DATA_WIDTH - 1 downto 0) := (others => '0');
    signal s_axis_tlast  : std_logic := '0';
    signal s_axis_tready : std_logic;

    signal m_axis_tvalid : std_logic;
    signal m_axis_tdata  : std_logic_vector(DATA_WIDTH - 1 downto 0);
    signal m_axis_tlast  : std_logic;
    signal m_axis_tready : std_logic := '1';

begin

    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.balance_controller
        generic map (
            DATA_WIDTH => DATA_WIDTH,
            JSTK_WIDTH => JSTK_WIDTH,
            N          => N
        )
        port map (
            aclk    => clk,
            aresetn => rstn,

            balance_in => balance_in,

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
        wait for 5 * CLK_PERIOD;

        rstn <= '1';
        wait until rising_edge(clk);

        -- TEST 1: balance centered, left channel unchanged
        balance_in <= std_logic_vector(to_unsigned(512, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(1000, DATA_WIDTH)
            report "TEST 1 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 2: balance centered, right channel unchanged
        balance_in <= std_logic_vector(to_unsigned(512, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        s_axis_tlast <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(1000, DATA_WIDTH)
            report "TEST 2 FAILED"
            severity error;

        assert m_axis_tlast = '1'
            report "TEST 2 TLAST FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 3: joystick right, left channel /2
        balance_in <= std_logic_vector(to_unsigned(576, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(500, DATA_WIDTH)
            report "TEST 3 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 4: joystick right, right channel unchanged
        balance_in <= std_logic_vector(to_unsigned(576, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        s_axis_tlast <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(1000, DATA_WIDTH)
            report "TEST 4 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 5: joystick right stronger, left channel /4
        balance_in <= std_logic_vector(to_unsigned(640, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(250, DATA_WIDTH)
            report "TEST 5 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 6: joystick left, right channel /2
        balance_in <= std_logic_vector(to_unsigned(448, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        s_axis_tlast <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(500, DATA_WIDTH)
            report "TEST 6 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 7: joystick left, left channel unchanged
        balance_in <= std_logic_vector(to_unsigned(448, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1000, DATA_WIDTH));
        s_axis_tlast <= '0';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(1000, DATA_WIDTH)
            report "TEST 7 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 8: negative sample attenuation
        balance_in <= std_logic_vector(to_unsigned(448, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(-1000, DATA_WIDTH));
        s_axis_tlast <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        s_axis_tlast <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(-500, DATA_WIDTH)
            report "TEST 8 FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 9: TLAST propagation
        balance_in <= std_logic_vector(to_unsigned(512, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(1234, DATA_WIDTH));
        s_axis_tlast <= '1';
        s_axis_tvalid <= '1';
        wait until rising_edge(clk);
        s_axis_tvalid <= '0';
        s_axis_tlast <= '0';
        wait for 1 ns;

        assert signed(m_axis_tdata) = to_signed(1234, DATA_WIDTH)
            report "TEST 9 DATA FAILED"
            severity error;

        assert m_axis_tlast = '1'
            report "TEST 9 TLAST FAILED"
            severity error;

        wait until rising_edge(clk);

        -- TEST 10: backpressure
        balance_in <= std_logic_vector(to_unsigned(512, JSTK_WIDTH));
        s_axis_tdata <= std_logic_vector(to_signed(2222, DATA_WIDTH));
        s_axis_tlast <= '0';
        s_axis_tvalid <= '1';
        m_axis_tready <= '0';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert m_axis_tvalid = '1'
            report "TEST 10 VALID FAILED"
            severity error;

        assert s_axis_tready = '0'
            report "TEST 10 READY FAILED"
            severity error;

        m_axis_tready <= '1';
        s_axis_tvalid <= '0';

        wait until rising_edge(clk);
        wait for 1 ns;

        assert s_axis_tready = '1'
            report "TEST 10 READY RECOVERY FAILED"
            severity error;

        report "All balance_controller tests completed successfully."
            severity note;

        std.env.stop;
        wait;
    end process;

end architecture;
