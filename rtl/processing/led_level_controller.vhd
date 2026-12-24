library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

use IEEE.NUMERIC_STD.ALL;

entity led_level_controller is
    generic(
        NUM_LEDS : positive := 16;
        CHANNEL_LENGTH  : positive := 24;   -- 3 Byte for AXIS audio I2S
        refresh_time_ms: positive :=1;      -- refresh the LEDS every refresh_time_ms
        clock_period_ns: positive :=10      -- base time
    );
    Port (
        
        aclk			: in std_logic;
        aresetn			: in std_logic;
        
        led    : out std_logic_vector(NUM_LEDS-1 downto 0);

        s_axis_tvalid	: in std_logic;
        s_axis_tdata	: in std_logic_vector(CHANNEL_LENGTH-1 downto 0);
        s_axis_tlast    : in std_logic;
        s_axis_tready	: out std_logic

    );
end led_level_controller;

architecture Behavioral of led_level_controller is

	type state_type is (SAMPLING, SUMMING, AVERAGING, MSB, REFRESH_LED);
	signal state			: state_type := SAMPLING;
	
	constant ms : unsigned(31 downto 0) := to_unsigned((refresh_time_ms * 1_000_000) / clock_period_ns, 32);
	
	signal left_sample_1 : signed(CHANNEL_LENGTH downto 0);
	signal left_sample_2 : signed(CHANNEL_LENGTH downto 0);
	signal right_sample : signed(CHANNEL_LENGTH downto 0);
	signal sum : unsigned(CHANNEL_LENGTH downto 0);
	signal average : unsigned(CHANNEL_LENGTH-1 downto 0);
	signal index : integer;
	signal counter : unsigned(ms'length-1 downto 0);
	signal s_last : std_logic := '0';
	signal s_led : std_logic_vector(NUM_LEDS-1 downto 0);
	
    function find_msb(
	       x : std_logic_vector
        ) return integer is
        begin
            for i in x'high downto x'low loop
                if x(i) = '1' then
                    return i;
                end if;
            end loop;
        return 0;
    end function;

begin

    -- A non-blocking, intentionally decimated visual meter. Samples arriving
    -- during the four calculation cycles are ignored, never backpressured.
    assert CHANNEL_LENGTH >= NUM_LEDS and refresh_time_ms * 1000000 >= clock_period_ns
        report "Unsupported meter dimensions or refresh interval" severity failure;
    s_axis_tready <= '1';
    led <= s_led;

	process (aclk)
	begin
		if rising_edge(aclk) then
			if aresetn = '0' then
			
			     state <= SAMPLING;
                 counter <= (others=>'0');

                 left_sample_1 <= (others=>'0');
                 left_sample_2 <= (others=>'0');
                 right_sample <= (others=>'0');
                    
                 sum <= (others=>'0');
                 average <= (others=>'0');
                   
                 index <= 0;
                 
                 s_last <= '0';
                   
                 s_led <= (others=>'0');

            
            else
            
				case state is
				    when SAMPLING =>
				    
				        if counter /= ms - 1 then
                            counter <= counter +1;
                        else 
                            counter <= (others=>'0');
                            state		<= SUMMING;
                        end if;
                        
                        if s_axis_tvalid = '1' then
                            s_last <= s_axis_tlast;
                            
                            if s_axis_tlast ='0' then
                                if signed(s_axis_tdata) < 0 then
--                                  È negativo: invertiamo il segno (VHDL fa l'inversione + 1) e portiamo a 25 bit
                                    left_sample_1 <= -resize(signed(s_axis_tdata), CHANNEL_LENGTH + 1);
                                else
--                                   È positivo: lo teniamo così com'è e lo portiamo a 25 bit
                                    left_sample_1 <= resize(signed(s_axis_tdata), CHANNEL_LENGTH + 1);
                                end if;
                                left_sample_2 <= left_sample_1;
                            else
                                if signed(s_axis_tdata) < 0 then
                                     right_sample <= -resize(signed(s_axis_tdata), CHANNEL_LENGTH + 1);
                                else
                                    right_sample <= resize(signed(s_axis_tdata), CHANNEL_LENGTH + 1);
                                end if;
                            end if;
                            
                        end if;
				    
				    when SUMMING =>
				    
				        if s_last ='1' then
				            sum <= unsigned(right_sample + left_sample_1);
				        else   
                            sum <= unsigned(right_sample + left_sample_2);
				        end if;
				        
				        state		<= AVERAGING;
				    
				    when AVERAGING =>
				    
				        average <= resize(shift_right(sum, 1), CHANNEL_LENGTH);
				        state		<= MSB;
				    
				    when MSB =>
				    
				        index <= find_msb(std_logic_vector(average));
				        state		<= REFRESH_LED;
				    
				    when REFRESH_LED =>
				    
				        if index < CHANNEL_LENGTH - NUM_LEDS then
				        
				            s_led <= (others=>'0');
				            
				        elsif index >= CHANNEL_LENGTH - 1 then
				        
                            s_led <= (others=>'1');
				            
                        else
                        
                            s_led((index-(CHANNEL_LENGTH-NUM_LEDS)) downto 0) <= (others =>'1');
                            s_led(s_led'high downto (index-(CHANNEL_LENGTH-NUM_LEDS)+1)) <= (others =>'0');
				        
				        end if;
				        
				        state		<= SAMPLING;

                end case;
            end if;    
        end if;
    end process;
end Behavioral;
