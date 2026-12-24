library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity binary_to_decimal is
    generic (
        INPUT_WIDTH : integer := 7
    );
    port (
        clk : in std_logic;

        binary_in : in  std_logic_vector(INPUT_WIDTH - 1 downto 0);

        tens : out std_logic_vector(3 downto 0) := (others => '0');
        unit : out std_logic_vector(3 downto 0) := (others => '0')
    );
end entity binary_to_decimal;

architecture rtl of binary_to_decimal is
begin
    assert INPUT_WIDTH > 0 report "Invalid input width" severity failure;

    process(clk)
        variable value_int : integer range 0 to 60 := 0;
        variable tens_int  : integer range 0 to 6 := 0;
        variable units_int : integer range 0 to 9 := 0;
    begin

        if rising_edge(clk) then
            
            -- The display accepts countdown values only; clip malformed or out-of-range input.
            if unsigned(binary_in) > 60 then
                value_int := 60;
            else
                value_int := to_integer(unsigned(binary_in));
            end if;

            tens_int  := value_int / 10;
            units_int := value_int mod 10;

            tens <= std_logic_vector(to_unsigned(tens_int, 4));
            unit <= std_logic_vector(to_unsigned(units_int, 4));

        end if;

    end process;

end architecture rtl;
