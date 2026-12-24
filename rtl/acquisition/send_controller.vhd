library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity send_controller is
    generic(
        DATA_LENGHT  : positive := 16   -- 2 byte of TDATA in FLOAT COMPRESSOR
    );
    port (
        aclk   : in std_logic;
        aresetn : in std_logic;

        s_axis_tvalid	: in std_logic;
        s_axis_tdata	: in std_logic_vector(DATA_LENGHT-1 downto 0);
        s_axis_tlast    : in std_logic;
        s_axis_tready	: out std_logic;

        m_axis_tvalid	: out std_logic;
        m_axis_tdata	: out std_logic_vector(DATA_LENGHT-1 downto 0);
        m_axis_tready	: in std_logic;

        send_audio    : in std_logic
    );
end entity send_controller;

architecture rtl of send_controller is

type state_type is (WAIT_PACKETS, TX_SX, TX_DX);
signal state    : state_type;
signal audio_sx : signed(DATA_LENGHT-1 downto 0);
signal audio_dx : signed(DATA_LENGHT-1 downto 0);
signal flag_sx : STD_LOGIC := '0';

begin
	with state select s_axis_tready <=
		'1'	when WAIT_PACKETS,
		'0'	when TX_SX,
		'0'	when TX_DX;

		
	with state select m_axis_tvalid <=
		'0'	when WAIT_PACKETS,
		'1'	when TX_SX,
		'1'	when TX_DX;
	
	with state select m_axis_tdata <=
		(others => '-')	when WAIT_PACKETS,
		STD_LOGIC_VECTOR(audio_sx)	when TX_SX,
		STD_LOGIC_VECTOR(audio_dx)	when TX_DX;	
		
    process (aclk)
    begin

        if rising_edge(aclk) then
            
            if aresetn = '0' then
                state   <= WAIT_PACKETS;
                audio_sx <= (others=>'0');
                audio_dx <= (others=>'0');
                flag_sx <= '0';
            else
                case state is
					
					when WAIT_PACKETS =>
					
					   if send_audio = '0' then
                               -- Discard a partial frame; already-buffered complete frames may drain.
                               flag_sx <= '0';
                           elsif s_axis_tvalid = '1' then
					       if s_axis_tlast = '0' then
					           audio_sx <= signed(s_axis_tdata);
					           flag_sx <= '1';
                           else
                            if flag_sx = '1' then
                                audio_dx <= signed(s_axis_tdata);
                                flag_sx <= '0';
                                state <= TX_SX;
                             end if; 
                            end if;
                       end if;
					
					when TX_SX =>
					   
					   if m_axis_tready = '1' then
					       state <= TX_DX;
                       end if;
					
					when TX_DX =>
					
					   if m_axis_tready = '1' then
					       state <= WAIT_PACKETS;
                       end if;										
               end case;
            end if;  
        end if;
    end process;


end rtl;
