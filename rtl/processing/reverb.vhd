library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
entity reverb is
    generic(
        LOG2_DELAY_INCR : integer :=1;              -- CONSTANT DO NOT TOUCH
        CHANNEL_LENGTH  : integer := 24;            -- 3 byte for audio
        DELAY_LENGTH  : integer := 10;              -- JSTK axis dimension
        DELAY_INIT : integer := 882;                -- 20 ms                    INIT VALUE  DO NOT TOUCH
        GAIN_LENGTH : integer := 10;                -- JSTK axis dimension
        GAIN_INIT_FRAC : integer := 614;            --614/(2^10) ~= 0.6         INIT VALUE  DO NOT TOUCH
        HIGHER_BOUND	: integer := 2**23-1;	    -- Inclusive (max value of TDATA at 24 bit signed)
		LOWER_BOUND		: integer := -2**23		    -- Inclusive (min value of TDATA at 24 bit signed)
    );
    Port (
        
            aclk			: in std_logic;
            aresetn			: in std_logic;
            
            enable_reverb   : in std_logic;

            delay_in        : in std_logic_vector(DELAY_LENGTH-1 downto 0);

            gain_in         : in std_logic_vector(GAIN_LENGTH-1 downto 0);
    
            s_axis_tvalid	: in std_logic;
            s_axis_tdata	: in std_logic_vector(CHANNEL_LENGTH-1 downto 0);
            s_axis_tlast    : in std_logic;
            s_axis_tready	: out std_logic;
    
            m_axis_tvalid	: out std_logic;
            m_axis_tdata	: out std_logic_vector(CHANNEL_LENGTH-1 downto 0);
            m_axis_tlast	: out std_logic;
            m_axis_tready	: in std_logic
        );
end reverb;

architecture Behavioral of reverb is
    component delay is
        generic(
            CHANNEL_LENGTH  : integer;
            DELAY_LENGTH  : integer;
            DELAY_INIT : integer;
            LOG2_DELAY_INCR : integer
        );
        Port (
            
                aclk			: in std_logic;
                aresetn			: in std_logic;
                
                delay_in        : in std_logic_vector(DELAY_LENGTH-1 downto 0);
        
                data_in	        : in std_logic_vector(CHANNEL_LENGTH-1 downto 0);
                data_in_valid	: in std_logic;
        
                data_out	    : out std_logic_vector(CHANNEL_LENGTH-1 downto 0)
        );
    end component;
    
    constant WIDE_WIDTH : integer := CHANNEL_LENGTH + GAIN_LENGTH;

    type state is (WAIT_AUDIO, PRODUCT, SHIFT, SUM, SATURATION, SEND);
	signal state_reverb			: state := WAIT_AUDIO;   
	signal y_sample : signed(CHANNEL_LENGTH-1 downto 0);
	signal x_sample : signed(CHANNEL_LENGTH-1 downto 0);
	signal delayed_left     : std_logic_vector(CHANNEL_LENGTH-1 downto 0); 
    signal delayed_right    : std_logic_vector(CHANNEL_LENGTH-1 downto 0); 
	signal s_delayed_sample : std_logic_vector(CHANNEL_LENGTH-1 downto 0); 
	
	signal mul_res : signed(GAIN_LENGTH+CHANNEL_LENGTH downto 0); 
	signal data_gain : signed(CHANNEL_LENGTH-1 downto 0);
	signal sum_res : signed(CHANNEL_LENGTH downto 0);
	
	signal s_gain : STD_LOGIC_VECTOR(GAIN_LENGTH-1 downto 0);
	signal s_last : STD_LOGIC;
	
	signal delay_left_en    : std_logic := '0';  
    signal delay_right_en   : std_logic :='0';

	
function saturate_signed (
        value : signed(CHANNEL_LENGTH  downto 0)
    ) return signed is
        variable result    : signed(CHANNEL_LENGTH - 1 downto 0);
    begin

        if value >  to_signed(HIGHER_BOUND, CHANNEL_LENGTH+1) then
            result := to_signed(HIGHER_BOUND, CHANNEL_LENGTH);
        elsif value <  to_signed(LOWER_BOUND, CHANNEL_LENGTH+1) then
            result := to_signed(LOWER_BOUND, CHANNEL_LENGTH);
        else
            result := resize(value, CHANNEL_LENGTH);
        end if;

        return result;
    end function;

begin

    -- The live joystick input sets gain; GAIN_INIT_FRAC is retained for interface
    -- compatibility and does not override the supplied gain_in.
    assert CHANNEL_LENGTH = 24 and GAIN_LENGTH = 10 and DELAY_LENGTH = 10
        report "Unsupported reverb dimensions" severity failure;
    assert LOWER_BOUND >= -2**23 and HIGHER_BOUND <= 2**23-1 and LOWER_BOUND <= HIGHER_BOUND
        report "Invalid reverb clipping bounds" severity failure;

inst_delay_left : delay 
        generic map(
            CHANNEL_LENGTH  => CHANNEL_LENGTH,
            DELAY_LENGTH    => DELAY_LENGTH,
            DELAY_INIT      => DELAY_INIT,
            LOG2_DELAY_INCR => LOG2_DELAY_INCR
        )
        port map(
            aclk            => aclk,
            aresetn         => aresetn,
            delay_in        => delay_in,
            data_in         => std_logic_vector(y_sample), 
            data_in_valid   => delay_left_en,              
            data_out        => delayed_left             
        );
        

inst_delay_right : delay  
        generic map(
            CHANNEL_LENGTH  => CHANNEL_LENGTH,
            DELAY_LENGTH    => DELAY_LENGTH,
            DELAY_INIT      => DELAY_INIT,
            LOG2_DELAY_INCR => LOG2_DELAY_INCR
        )
        port map(
            aclk            => aclk,
            aresetn         => aresetn,
            delay_in        => delay_in,
            data_in         => std_logic_vector(y_sample),
            data_in_valid   => delay_right_en,              
            data_out        => delayed_right             
        );
	with state_reverb select s_axis_tready <=
		'1'					when WAIT_AUDIO,
		'0' when others;
		
	with state_reverb select m_axis_tvalid <=
		'1'					when SEND,
		'0' when others;
		
		
	with state_reverb select m_axis_tdata <=
		std_logic_vector(y_sample)		when SEND,
		(others=>'-')					when others;
		
	with state_reverb select m_axis_tlast <=
		s_last					when SEND,
		'-'    when others;

	process (aclk)
	begin
		if rising_edge(aclk) then
			if aresetn = '0' then  
                state_reverb   <= WAIT_AUDIO;
                y_sample       <= (others => '0');
                x_sample       <= (others => '0');
                delay_left_en  <= '0';
                delay_right_en <= '0';
                s_last         <= '0';
                mul_res        <= (others => '0');
                data_gain      <= (others => '0');
                sum_res        <= (others => '0');
                s_gain         <= (others => '0');
                s_delayed_sample <= (others => '0');
            
            else
                delay_left_en  <= '0'; 
                delay_right_en <= '0'; 
				case state_reverb is
					when WAIT_AUDIO =>
					   if s_axis_tvalid = '1' and enable_reverb = '1'  then 
					       x_sample <= signed(s_axis_tdata);  
					       s_last <= s_axis_tlast;  
					       s_gain <= gain_in;
					       state_reverb	<= PRODUCT;
					       if s_axis_tlast = '0' then 
                                s_delayed_sample <= delayed_left;
                           else
                                s_delayed_sample <= delayed_right;
                           end if;
					   elsif s_axis_tvalid = '1' and enable_reverb = '0' then
					       y_sample <= signed(s_axis_tdata);
					       s_last <= s_axis_tlast;
					       state_reverb <= SEND;
					   end if;
					   
					when PRODUCT =>
					   mul_res <= signed('0' & s_gain) * signed(s_delayed_sample);
					   state_reverb <= SHIFT;
					   
					when SHIFT =>
					   
					   data_gain <=resize(shift_right(mul_res, GAIN_LENGTH),CHANNEL_LENGTH);
					   state_reverb <= SUM;
					
					when SUM =>
					   
					   sum_res <= resize(x_sample, CHANNEL_LENGTH+1) + resize(data_gain, CHANNEL_LENGTH+1);
					   state_reverb <= SATURATION;
					
					when SATURATION =>
					   
					   y_sample <= saturate_signed(sum_res);
					   state_reverb <= SEND;    
					
					when SEND =>
					   
					   if m_axis_tready = '1' then
					   
                            if s_last = '0' then  --in base a t_last scelgo quale enable attivare
                                delay_left_en <= '1';
                            else
                                delay_right_en <= '1';
                            end if;
					   
					       state_reverb <= WAIT_AUDIO;
					   end if;
					   
                end case;
            end if;    
        end if;
    end process;
end Behavioral;

