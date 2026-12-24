library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- s_axis_tlast = 0 -> LEFT channel
-- s_axis_tlast = 1 -> RIGHT channel

entity moving_average is
    generic (
        LOG2_LEN       : integer := 5;
        CHANNEL_LENGHT : integer := 24
    );
    port (
        aclk    : in std_logic;
        aresetn : in std_logic;

        enable_filter : in std_logic;

        s_axis_tvalid : in  std_logic;
        s_axis_tdata  : in  std_logic_vector(CHANNEL_LENGHT - 1 downto 0);
        s_axis_tlast  : in  std_logic;
        s_axis_tready : out std_logic;

        m_axis_tvalid : out std_logic;
        m_axis_tdata  : out std_logic_vector(CHANNEL_LENGHT - 1 downto 0);
        m_axis_tlast  : out std_logic;
        m_axis_tready : in  std_logic
    );
end entity moving_average;

architecture rtl of moving_average is

    constant FILTER_LEN : integer := 2 ** LOG2_LEN;

    subtype sample_t is signed(CHANNEL_LENGHT - 1 downto 0);
    subtype accumulator_t is signed(CHANNEL_LENGHT + LOG2_LEN downto 0);

    type sample_buffer_t is array (0 to FILTER_LEN - 1) of sample_t;

    signal left_buffer  : sample_buffer_t := (others => (others => '0'));
    signal right_buffer : sample_buffer_t := (others => (others => '0'));

    signal left_index  : integer range 0 to FILTER_LEN - 1 := 0;
    signal right_index : integer range 0 to FILTER_LEN - 1 := 0;

    signal left_accumulator  : accumulator_t := (others => '0');
    signal right_accumulator : accumulator_t := (others => '0');

    signal out_valid : std_logic := '0';
    signal out_last  : std_logic := '0';
    signal out_data  : std_logic_vector(CHANNEL_LENGHT - 1 downto 0) := (others => '0');

begin

    s_axis_tready <= (not out_valid) or m_axis_tready;

    m_axis_tvalid <= out_valid;
    m_axis_tlast  <= out_last;
    m_axis_tdata  <= out_data;

    process (aclk)
        variable input_sample     : sample_t;
        variable next_accumulator : accumulator_t;
        variable averaged_sample  : sample_t;
    begin
        if rising_edge(aclk) then

            if aresetn = '0' then
                left_buffer  <= (others => (others => '0'));
                right_buffer <= (others => (others => '0'));

                left_index  <= 0;
                right_index <= 0;

                left_accumulator  <= (others => '0');
                right_accumulator <= (others => '0');

                out_valid <= '0';
                out_last  <= '0';
                out_data  <= (others => '0');

            else

                if s_axis_tvalid = '1' and ((not out_valid) or m_axis_tready) = '1' then

                    input_sample := signed(s_axis_tdata);

                    if s_axis_tlast = '0' then

                        ------------------------------------------------
                        -- LEFT channel
                        ------------------------------------------------
                        next_accumulator :=
                            left_accumulator
                            + resize(input_sample, left_accumulator'length)
                            - resize(left_buffer(left_index), left_accumulator'length);

                        left_buffer(left_index) <= input_sample;
                        left_accumulator <= next_accumulator;

                        if left_index = FILTER_LEN - 1 then
                            left_index <= 0;
                        else
                            left_index <= left_index + 1;
                        end if;

                    else

                        ------------------------------------------------
                        -- RIGHT channel
                        ------------------------------------------------
                        next_accumulator :=
                            right_accumulator
                            + resize(input_sample, right_accumulator'length)
                            - resize(right_buffer(right_index), right_accumulator'length);

                        right_buffer(right_index) <= input_sample;
                        right_accumulator <= next_accumulator;

                        if right_index = FILTER_LEN - 1 then
                            right_index <= 0;
                        else
                            right_index <= right_index + 1;
                        end if;

                    end if;

                    if enable_filter = '1' then
                        averaged_sample :=
                            resize(
                                shift_right(next_accumulator, LOG2_LEN),
                                CHANNEL_LENGHT
                            );

                        out_data <= std_logic_vector(averaged_sample);
                    else
                        out_data <= s_axis_tdata;
                    end if;

                    out_last  <= s_axis_tlast;
                    out_valid <= '1';

                elsif m_axis_tready = '1' then
                    out_valid <= '0';
                end if;

            end if;

        end if;
    end process;

end architecture rtl;
