library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity effect_selector is
    generic(
        JOYSTICK_LENGHT  : integer := 10    -- 10 bit for X and Y axis
    );
    Port (
        clk : in STD_LOGIC;
        resetn : in STD_LOGIC;
        effect : in STD_LOGIC;
        jstck_x : in STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0);
        jstck_y : in STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0);
        volume : out STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0);
        balance : out STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0);
        gain : out STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0);
        delay : out STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0)
    );
end effect_selector;

architecture Behavioral of effect_selector is
    constant NEUTRAL : std_logic_vector(JOYSTICK_LENGHT-1 downto 0) := std_logic_vector(to_unsigned(2**(JOYSTICK_LENGHT-1), JOYSTICK_LENGHT));

signal s_volume : STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0) := NEUTRAL;
signal s_balance : STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0) := NEUTRAL;
signal s_gain : STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0) := (others=>'0');
signal s_delay : STD_LOGIC_VECTOR(JOYSTICK_LENGHT-1 downto 0) := (others=>'0');

begin

volume <= s_volume;
balance <= s_balance;
gain <= s_gain;
delay <= s_delay;

    process (clk)
    begin

        if rising_edge(clk) then
            
            if resetn = '0' then
				
				s_volume <= NEUTRAL;
				s_balance <= NEUTRAL;
				s_gain <= (others=>'0');
				s_delay <= (others=>'0');
							    
            else
                if effect = '0' then
                    
                    s_balance <= jstck_x;
                    s_volume <= jstck_y;
                    
                else
                
                    s_gain <= jstck_x;
                    s_delay <= jstck_y;
                    
                end if;
            end if;  
        end if;
    end process;


end Behavioral;
