library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity output_sel is
    generic (
        TDATA_WIDTH  : positive := 24;
        LED_WIDTH    : positive := 8;
        HIGHER_BOUND : integer  := 2**23 - 1;
        LOWER_BOUND  : integer  := -2**23
    );
    port (
        aclk    : in std_logic;
        aresetn : in std_logic;

        s_axis_tvalid : in  std_logic;
        s_axis_tdata  : in  std_logic_vector(TDATA_WIDTH - 1 downto 0);
        s_axis_tlast  : in  std_logic;
        s_axis_tready : out std_logic;

        m_axis_tvalid : out std_logic;
        m_axis_tdata  : out std_logic_vector(TDATA_WIDTH - 1 downto 0);
        m_axis_tlast  : out std_logic;
        m_axis_tready : in  std_logic;

        toggle : in std_logic;

        led_r : out std_logic_vector(LED_WIDTH - 1 downto 0);
        led_g : out std_logic_vector(LED_WIDTH - 1 downto 0);
        led_b : out std_logic_vector(LED_WIDTH - 1 downto 0)
    );
end entity output_sel;

architecture rtl of output_sel is

    type out_sel_type is (
        l_r,
        mute,
        l_l,
        r_r,
        lpr_lpr,
        lmr_lmr,
        lpr_lmr,
        lmr_lpr
    );

    type state_type is (
        WAIT_LEFT,
        WAIT_RIGHT,
        SEND_LEFT,
        SEND_RIGHT
    );

    subtype sample_t is signed(TDATA_WIDTH - 1 downto 0);
    subtype wide_sample_t is signed(TDATA_WIDTH downto 0);

    signal out_sel : out_sel_type := l_r;
    signal state   : state_type := WAIT_LEFT;

    signal toggle_d : std_logic := '0';

    signal left_sample  : sample_t := (others => '0');
    signal right_sample : sample_t := (others => '0');

    signal left_out  : sample_t := (others => '0');
    signal right_out : sample_t := (others => '0');

    function next_output_mode (
        current_mode : out_sel_type
    ) return out_sel_type is
    begin
        case current_mode is
            when l_r     => return mute;
            when mute    => return l_l;
            when l_l     => return r_r;
            when r_r     => return lpr_lpr;
            when lpr_lpr => return lmr_lmr;
            when lmr_lmr => return lpr_lmr;
            when lpr_lmr => return lmr_lpr;
            when lmr_lpr => return l_r;
        end case;
    end function;

    function saturate (
        value : wide_sample_t
    ) return sample_t is
        variable result : sample_t;
    begin
        if value > to_signed(HIGHER_BOUND, value'length) then
            result := to_signed(HIGHER_BOUND, TDATA_WIDTH);
        elsif value < to_signed(LOWER_BOUND, value'length) then
            result := to_signed(LOWER_BOUND, TDATA_WIDTH);
        else
            result := resize(value, TDATA_WIDTH);
        end if;

        return result;
    end function;

begin

    assert TDATA_WIDTH = 24 and LOWER_BOUND >= -2**23 and HIGHER_BOUND <= 2**23-1 and LOWER_BOUND <= HIGHER_BOUND
        report "Unsupported channel width or clipping bounds" severity failure;

    with out_sel select led_r <=
        (others => '1') when l_r,
        (others => '1') when mute,
        (others => '1') when l_l,
        (others => '1') when r_r,
        (others => '0') when lpr_lpr,
        (others => '0') when lmr_lmr,
        (others => '0') when lpr_lmr,
        (others => '0') when lmr_lpr;

    with out_sel select led_g <=
        (others => '1') when l_r,
        (others => '1') when mute,
        (others => '0') when l_l,
        (others => '0') when r_r,
        (others => '1') when lpr_lpr,
        (others => '1') when lmr_lmr,
        (others => '0') when lpr_lmr,
        (others => '0') when lmr_lpr;

    with out_sel select led_b <=
        (others => '1') when l_r,
        (others => '0') when mute,
        (others => '1') when l_l,
        (others => '0') when r_r,
        (others => '1') when lpr_lpr,
        (others => '0') when lmr_lmr,
        (others => '1') when lpr_lmr,
        (others => '0') when lmr_lpr;

    s_axis_tready <= '1' when state = WAIT_LEFT or state = WAIT_RIGHT else '0';

    m_axis_tvalid <= '1' when state = SEND_LEFT or state = SEND_RIGHT else '0';

    m_axis_tdata <= std_logic_vector(left_out)  when state = SEND_LEFT  else
                    std_logic_vector(right_out) when state = SEND_RIGHT else
                    (others => '0');

    m_axis_tlast <= '0' when state = SEND_LEFT else
                    '1' when state = SEND_RIGHT else
                    '0';

    process (aclk)
        variable left_v  : sample_t;
        variable right_v : sample_t;

        variable sum_v  : wide_sample_t;
        variable diff_v : wide_sample_t;
    begin
        if rising_edge(aclk) then

            if aresetn = '0' then
                out_sel  <= l_r;
                state    <= WAIT_LEFT;
                toggle_d <= '0';

                left_sample  <= (others => '0');
                right_sample <= (others => '0');

                left_out  <= (others => '0');
                right_out <= (others => '0');

            else

                toggle_d <= toggle;

                if toggle = '1' and toggle_d = '0' then
                    out_sel <= next_output_mode(out_sel);
                end if;

                case state is

                    when WAIT_LEFT =>
                        if s_axis_tvalid = '1' and s_axis_tlast = '0' then
                            left_sample <= signed(s_axis_tdata);
                            state <= WAIT_RIGHT;
                        end if;

                    when WAIT_RIGHT =>
                        if s_axis_tvalid = '1' and s_axis_tlast = '0' then
                            -- Recover from a duplicate left sample using the most recent left.
                            left_sample <= signed(s_axis_tdata);
                        elsif s_axis_tvalid = '1' and s_axis_tlast = '1' then
                            right_sample <= signed(s_axis_tdata);

                            left_v  := left_sample;
                            right_v := signed(s_axis_tdata);

                            sum_v  := resize(left_v,  TDATA_WIDTH + 1)
                                    + resize(right_v, TDATA_WIDTH + 1);

                            diff_v := resize(left_v,  TDATA_WIDTH + 1)
                                    - resize(right_v, TDATA_WIDTH + 1);

                            case out_sel is

                                when l_r =>
                                    left_out  <= left_v;
                                    right_out <= right_v;

                                when mute =>
                                    left_out  <= (others => '0');
                                    right_out <= (others => '0');

                                when l_l =>
                                    left_out  <= left_v;
                                    right_out <= left_v;

                                when r_r =>
                                    left_out  <= right_v;
                                    right_out <= right_v;

                                when lpr_lpr =>
                                    left_out  <= saturate(sum_v);
                                    right_out <= saturate(sum_v);

                                when lmr_lmr =>
                                    left_out  <= saturate(diff_v);
                                    right_out <= saturate(diff_v);

                                when lpr_lmr =>
                                    left_out  <= saturate(sum_v);
                                    right_out <= saturate(diff_v);

                                when lmr_lpr =>
                                    left_out  <= saturate(diff_v);
                                    right_out <= saturate(sum_v);

                            end case;

                            state <= SEND_LEFT;
                        end if;


                    when SEND_LEFT =>
                        if m_axis_tready = '1' then
                            state <= SEND_RIGHT;
                        end if;

                    when SEND_RIGHT =>
                        if m_axis_tready = '1' then
                            state <= WAIT_LEFT;
                        end if;

                end case;

            end if;

        end if;
    end process;

end architecture rtl;
