library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity float_compressor is
    generic (
        CHANNEL_LENGHT  : integer := 24;
        OUTPUT_LENGHT   : integer := 16;
        EXPONENT_LENGTH : integer := 4
    );
    port (
        aclk    : in std_logic;
        aresetn : in std_logic;

        s_axis_tvalid : in  std_logic;
        s_axis_tdata  : in  std_logic_vector(CHANNEL_LENGHT - 1 downto 0);
        s_axis_tlast  : in  std_logic;
        s_axis_tready : out std_logic;

        m_axis_tvalid : out std_logic;
        m_axis_tdata  : out std_logic_vector(OUTPUT_LENGHT - 1 downto 0);
        m_axis_tlast  : out std_logic;
        m_axis_tready : in  std_logic
    );
end entity float_compressor;

architecture rtl of float_compressor is

    constant SIGN_LENGTH     : integer := 1;
    constant MANTISSA_LENGTH : integer := OUTPUT_LENGHT - EXPONENT_LENGTH - SIGN_LENGTH;

    signal out_valid : std_logic := '0';
    signal out_data  : std_logic_vector(OUTPUT_LENGHT - 1 downto 0) := (others => '0');
    signal out_last  : std_logic := '0';

    function abs_signed_to_unsigned (
        value : signed
    ) return unsigned is
        variable result : unsigned(value'range);
    begin
        if value(value'high) = '1' then
            result := unsigned(not std_logic_vector(value)) + 1;
        else
            result := unsigned(value);
        end if;

        return result;
    end function;

begin

    assert CHANNEL_LENGHT = 24 and OUTPUT_LENGHT = 16 and EXPONENT_LENGTH = 4
        report "Supported compressor format is signed 24-bit to 16-bit" severity failure;

    s_axis_tready <= (not out_valid) or m_axis_tready;

    m_axis_tvalid <= out_valid;
    m_axis_tdata  <= out_data;
    m_axis_tlast  <= out_last;


    process (aclk)
        variable input_signed : signed(CHANNEL_LENGHT - 1 downto 0);
        variable magnitude    : unsigned(CHANNEL_LENGHT - 1 downto 0);

        variable leading_one_position : integer range 0 to CHANNEL_LENGHT - 1;
        variable exponent_value       : integer range 0 to (2 ** EXPONENT_LENGTH) - 1;

        variable mantissa_value : unsigned(MANTISSA_LENGTH - 1 downto 0);
        variable compressed     : std_logic_vector(OUTPUT_LENGHT - 1 downto 0);
    begin
        if rising_edge(aclk) then

            if aresetn = '0' then
                out_valid <= '0';
                out_data  <= (others => '0');
                out_last  <= '0';

            else

                if s_axis_tvalid = '1' and ((not out_valid) or m_axis_tready) = '1' then

                    input_signed := signed(s_axis_tdata);
                    magnitude    := abs_signed_to_unsigned(input_signed);

                    leading_one_position := 0;

                    for i in CHANNEL_LENGHT - 1 downto 0 loop
                        if magnitude(i) = '1' then
                            leading_one_position := i;
                            exit;
                        end if;
                    end loop;

                    if magnitude = 0 then
                        exponent_value := 0;
                        mantissa_value := (others => '0');

                    elsif leading_one_position < MANTISSA_LENGTH then
                        exponent_value := 0;
                        mantissa_value := resize(magnitude, MANTISSA_LENGTH);

                    else
                        exponent_value :=
                            leading_one_position - MANTISSA_LENGTH + 1;

                        mantissa_value :=
                            magnitude(
                                leading_one_position - 1 downto
                                leading_one_position - MANTISSA_LENGTH
                            );
                    end if;

                    compressed := (others => '0');

                    compressed(OUTPUT_LENGHT - 1) :=
                        input_signed(CHANNEL_LENGHT - 1);

                    compressed(
                        OUTPUT_LENGHT - 2 downto MANTISSA_LENGTH
                    ) :=
                        std_logic_vector(to_unsigned(exponent_value, EXPONENT_LENGTH));

                    compressed(MANTISSA_LENGTH - 1 downto 0) :=
                        std_logic_vector(mantissa_value);

                    out_data  <= compressed;
                    out_last  <= s_axis_tlast;
                    out_valid <= '1';

                elsif m_axis_tready = '1' then
                    out_valid <= '0';
                end if;

            end if;

        end if;
    end process;

end architecture rtl;
