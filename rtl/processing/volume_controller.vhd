library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity volume_controller is
    Generic (
        TDATA_WIDTH   : positive := 24;
        VOLUME_WIDTH  : positive := 10;
        VOLUME_STEP_2 : positive := 6;        -- volume_values_per_step = 2**VOLUME_STEP_2
        HIGHER_BOUND  : integer  := 2**23-1; -- max signed 24-bit value
        LOWER_BOUND   : integer  := -2**23   -- min signed 24-bit value
    );
    Port (
        aclk    : in std_logic;
        aresetn : in std_logic;

        s_axis_tvalid : in std_logic;
        s_axis_tdata  : in std_logic_vector(TDATA_WIDTH-1 downto 0);
        s_axis_tlast  : in std_logic;
        s_axis_tready : out std_logic;

        m_axis_tvalid : out std_logic;
        m_axis_tdata  : out std_logic_vector(TDATA_WIDTH-1 downto 0);
        m_axis_tlast  : out std_logic;
        m_axis_tready : in std_logic;

        volume : in std_logic_vector(VOLUME_WIDTH-1 downto 0)
    );
end volume_controller;

architecture Behavioral of volume_controller is

    constant WIDE_WIDTH : integer := TDATA_WIDTH + VOLUME_WIDTH;

    constant CENTER_VALUE : integer := 2 ** (VOLUME_WIDTH - 1);

    signal out_valid : std_logic := '0';
    signal out_data  : std_logic_vector(TDATA_WIDTH-1 downto 0) := (others => '0');
    signal out_last  : std_logic := '0';

    function saturate_signed (
        value : signed(WIDE_WIDTH-1 downto 0)
    ) return signed is
        variable result : signed(TDATA_WIDTH-1 downto 0);
    begin
        if value > to_signed(HIGHER_BOUND, WIDE_WIDTH) then
            result := to_signed(HIGHER_BOUND, TDATA_WIDTH);

        elsif value < to_signed(LOWER_BOUND, WIDE_WIDTH) then
            result := to_signed(LOWER_BOUND, TDATA_WIDTH);

        else
            result := resize(value, TDATA_WIDTH);
        end if;

        return result;
    end function;

    function apply_volume (
        sample       : signed(TDATA_WIDTH-1 downto 0);
        volume_value : unsigned(VOLUME_WIDTH-1 downto 0)
    ) return signed is
        variable volume_int : integer;
        variable delta      : integer;
        variable shift_val  : integer;

        variable wide_sample : signed(WIDE_WIDTH-1 downto 0);
        variable wide_result : signed(WIDE_WIDTH-1 downto 0);

        variable result : signed(TDATA_WIDTH-1 downto 0);
    begin
        volume_int := to_integer(volume_value);
        delta      := volume_int - CENTER_VALUE;

        if delta >= 0 then

            -- Gain side: every 2**VOLUME_STEP_2 joystick units doubles the volume.
            shift_val := delta / (2 ** VOLUME_STEP_2);

            wide_sample := resize(sample, WIDE_WIDTH);
            wide_result := shift_left(wide_sample, shift_val);

            result := saturate_signed(wide_result);

        else

            -- Attenuation side: every 2**VOLUME_STEP_2 joystick units halves the volume.
            shift_val := (-delta) / (2 ** VOLUME_STEP_2);

            result := shift_right(sample, shift_val);

        end if;

        return result;
    end function;

begin

    assert TDATA_WIDTH = 24 and VOLUME_WIDTH = 10 and VOLUME_STEP_2 = 6
        report "Supported volume configuration is 24-bit audio and 10-bit joystick" severity failure;
    assert LOWER_BOUND >= -2**23 and HIGHER_BOUND <= 2**23-1 and LOWER_BOUND <= HIGHER_BOUND
        report "Invalid volume clipping bounds" severity failure;

    s_axis_tready <= (not out_valid) or m_axis_tready;

    m_axis_tvalid <= out_valid;
    m_axis_tdata  <= out_data;
    m_axis_tlast  <= out_last;

    process (aclk)
        variable input_sample  : signed(TDATA_WIDTH-1 downto 0);
        variable output_sample : signed(TDATA_WIDTH-1 downto 0);
    begin
        if rising_edge(aclk) then

            if aresetn = '0' then
                out_valid <= '0';
                out_data  <= (others => '0');
                out_last  <= '0';

            else

                if s_axis_tvalid = '1' and ((not out_valid) or m_axis_tready) = '1' then

                    input_sample := signed(s_axis_tdata);

                    output_sample := apply_volume(
                        input_sample,
                        unsigned(volume)
                    );

                    out_data  <= std_logic_vector(output_sample);
                    out_last  <= s_axis_tlast;
                    out_valid <= '1';

                elsif m_axis_tready = '1' then
                    out_valid <= '0';
                end if;

            end if;

        end if;
    end process;

end Behavioral;
