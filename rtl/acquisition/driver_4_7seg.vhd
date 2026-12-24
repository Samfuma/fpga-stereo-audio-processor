library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity driver_4_7seg is
    generic(
        mux_time_ms     : integer := 1;
        clock_period_ns : integer := 10
    );
    port(
        clk    : in  std_logic;
        resetn : in  std_logic;

        num1   : in std_logic_vector(3 downto 0);
        num2   : in std_logic_vector(3 downto 0);
        num3   : in std_logic_vector(3 downto 0);
        num4   : in std_logic_vector(3 downto 0);

        an  : out std_logic_vector(3 downto 0);
        seg : out std_logic_vector(0 to 6);
        dp  : out std_logic
    );
end driver_4_7seg;

architecture rtl of driver_4_7seg is

    constant MUX_LIMIT : integer := mux_time_ms * 1000000 / clock_period_ns;

    signal sel : unsigned(1 downto 0) := (others => '0');
    signal cnt : integer range 0 to MUX_LIMIT - 1 := 0;

    function dec(
        n : std_logic_vector(3 downto 0)
    ) return std_logic_vector is
    begin
        case n is
            when "0000" => return "0000001"; -- 0
            when "0001" => return "1001111"; -- 1
            when "0010" => return "0010010"; -- 2
            when "0011" => return "0000110"; -- 3
            when "0100" => return "1001100"; -- 4
            when "0101" => return "0100100"; -- 5
            when "0110" => return "0100000"; -- 6
            when "0111" => return "0001111"; -- 7
            when "1000" => return "0000000"; -- 8
            when "1001" => return "0000100"; -- 9
            when "1010" => return "0001000"; -- A
            when "1011" => return "1100000"; -- b
            when "1100" => return "0110001"; -- C
            when "1101" => return "1000010"; -- d
            when "1110" => return "0110000"; -- E
            when "1111" => return "0111000"; -- F
            when others => return "1111111";
        end case;
    end function;

begin

    assert mux_time_ms > 0 and clock_period_ns > 0 and MUX_LIMIT > 0
        report "Invalid display multiplex timing" severity failure;

    process(clk)
    begin
        if rising_edge(clk) then
            if resetn = '0' then
                sel <= (others => '0');
                cnt <= 0;
            else
                if cnt = MUX_LIMIT - 1 then
                    cnt <= 0;
                    sel <= sel + 1;
                else
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;

    with sel select an <=
        "1110" when "00",
        "1101" when "01",
        "1011" when "10",
        "0111" when others;

    with sel select seg <=
        dec(num1) when "00",
        dec(num2) when "01",
        dec(num3) when "10",
        dec(num4) when others;

    dp <= '1';

end rtl;
