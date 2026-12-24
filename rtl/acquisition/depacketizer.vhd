library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity depacketizer is
    generic (
        TDATA_WIDTH : integer := 8;             -- UART is 1 byte
        HEADER : std_logic_vector := X"69";
        FOOTER : std_logic_vector := X"42";
        CLK_FREQ_HZ : integer := 100000000      -- Use this for remaining_minutes, remaining_seconds
    );
    port (
        aclk   : in std_logic;
        aresetn : in std_logic;

        s_axis_tvalid	: in std_logic;
		s_axis_tdata	: in std_logic_vector(TDATA_WIDTH-1 downto 0);
		s_axis_tready	: out std_logic;

        send_audio : out std_logic;
        remaining_minutes : out std_logic_vector(6 downto 0);   
        remaining_seconds : out std_logic_vector(6 downto 0)    
        
    );
end entity depacketizer;

architecture rtl of depacketizer is
    type parser_state is (WAIT_HEADER, READ_MINUTES, READ_SECONDS, READ_FOOTER, COUNT_DOWN);
    type stop_state is (STOP_HEADER, STOP_MINUTES, STOP_SECONDS, STOP_FOOTER);
    signal state : parser_state := WAIT_HEADER;
    signal stop_parser : stop_state := STOP_HEADER;
    signal minutes : integer range 0 to 60 := 0;
    signal seconds : integer range 0 to 59 := 0;
    signal ticks : integer range 0 to CLK_FREQ_HZ - 1 := 0;
begin
    assert CLK_FREQ_HZ > 0 and TDATA_WIDTH = 8 and HEADER'length = 8 and FOOTER'length = 8
        report "Expected a positive clock frequency and an 8-bit UART command" severity failure;
    s_axis_tready <= '1';
    send_audio <= '1' when state = COUNT_DOWN else '0';
    remaining_minutes <= std_logic_vector(to_unsigned(minutes, 7)) when state = COUNT_DOWN else (others => '0');
    remaining_seconds <= std_logic_vector(to_unsigned(seconds, 7)) when state = COUNT_DOWN else (others => '0');

    process(aclk)
        variable stop_now : boolean;
    begin
        if rising_edge(aclk) then
            if aresetn = '0' then
                state <= WAIT_HEADER;
                stop_parser <= STOP_HEADER;
                minutes <= 0;
                seconds <= 0;
                ticks <= 0;
            else
                case state is
                    when WAIT_HEADER =>
                        ticks <= 0;
                        stop_parser <= STOP_HEADER;
                        if s_axis_tvalid = '1' and s_axis_tdata = HEADER then
                            state <= READ_MINUTES;
                        end if;
                    when READ_MINUTES =>
                        if s_axis_tvalid = '1' then
                            if unsigned(s_axis_tdata) <= 60 then
                                minutes <= to_integer(unsigned(s_axis_tdata));
                                state <= READ_SECONDS;
                            else
                                state <= WAIT_HEADER;
                            end if;
                        end if;
                    when READ_SECONDS =>
                        if s_axis_tvalid = '1' then
                            if unsigned(s_axis_tdata) <= 59 then
                                seconds <= to_integer(unsigned(s_axis_tdata));
                                state <= READ_FOOTER;
                            else
                                state <= WAIT_HEADER;
                            end if;
                        end if;
                    when READ_FOOTER =>
                        if s_axis_tvalid = '1' then
                            ticks <= 0;
                            stop_parser <= STOP_HEADER;
                            if s_axis_tdata = FOOTER and (minutes /= 0 or seconds /= 0) then
                                state <= COUNT_DOWN;
                            else
                                state <= WAIT_HEADER;
                            end if;
                        end if;
                    when COUNT_DOWN =>
                        stop_now := false;
                        if s_axis_tvalid = '1' then
                            case stop_parser is
                                when STOP_HEADER =>
                                    if s_axis_tdata = HEADER then stop_parser <= STOP_MINUTES; end if;
                                when STOP_MINUTES =>
                                    if unsigned(s_axis_tdata) = 0 then stop_parser <= STOP_SECONDS;
                                    elsif s_axis_tdata = HEADER then stop_parser <= STOP_MINUTES;
                                    else stop_parser <= STOP_HEADER; end if;
                                when STOP_SECONDS =>
                                    if unsigned(s_axis_tdata) = 0 then stop_parser <= STOP_FOOTER;
                                    elsif s_axis_tdata = HEADER then stop_parser <= STOP_MINUTES;
                                    else stop_parser <= STOP_HEADER; end if;
                                when STOP_FOOTER =>
                                    if s_axis_tdata = FOOTER then stop_now := true;
                                    elsif s_axis_tdata = HEADER then stop_parser <= STOP_MINUTES;
                                    else stop_parser <= STOP_HEADER; end if;
                            end case;
                        end if;
                        -- Stop wins over the second tick; there is no extra zero-second interval.
                        if stop_now then
                            state <= WAIT_HEADER;
                            stop_parser <= STOP_HEADER;
                            ticks <= 0;
                            minutes <= 0;
                            seconds <= 0;
                        elsif ticks = CLK_FREQ_HZ - 1 then
                            ticks <= 0;
                            if minutes = 0 and seconds <= 1 then
                                state <= WAIT_HEADER;
                                stop_parser <= STOP_HEADER;
                                minutes <= 0;
                                seconds <= 0;
                            elsif seconds = 0 then
                                minutes <= minutes - 1;
                                seconds <= 59;
                            else
                                seconds <= seconds - 1;
                            end if;
                        else
                            ticks <= ticks + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;
