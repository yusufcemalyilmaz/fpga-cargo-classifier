-- One HC-SR04 measurement per start pulse. Result in whole centimetres (rounded).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity hcsr04 is
  generic (CLK_HZ : positive := 100_000_000);
  port (clk, rst, start, echo : in std_logic;
        trig, done, ok : out std_logic;
        cm : out unsigned(7 downto 0));
end entity;

architecture rtl of hcsr04 is
  constant CM_CYC  : positive := CLK_HZ / 1_000_000 * 58;     -- 58 us per cm
  constant TRIG_CYC: positive := CLK_HZ / 100_000;            -- 10 us
  constant TIMEOUT : positive := CLK_HZ / 40;                 -- 25 ms
  type state_t is (IDLE, PING, WAIT_HIGH, COUNT);
  signal state : state_t := IDLE;
  signal sync  : std_logic_vector(1 downto 0) := "00";
  signal t     : natural range 0 to TIMEOUT := 0;
  signal sub   : natural range 0 to CM_CYC - 1 := 0;
  signal dist  : unsigned(7 downto 0) := (others => '0');
begin
  trig <= '1' when state = PING else '0';

  process (clk) begin
    if rising_edge(clk) then
      sync <= sync(0) & echo;          -- echo is asynchronous
      done <= '0';
      if rst = '1' then
        state <= IDLE; ok <= '0'; cm <= (others => '0');
      else
        case state is
          when IDLE =>
            t <= 0;
            if start = '1' then state <= PING; end if;
          when PING =>
            if t = TRIG_CYC - 1 then t <= 0; state <= WAIT_HIGH;
            else t <= t + 1; end if;
          when WAIT_HIGH =>
            if sync(1) = '1' then
              t <= 0; sub <= CM_CYC / 2; dist <= (others => '0'); state <= COUNT;
            elsif t = TIMEOUT then ok <= '0'; done <= '1'; state <= IDLE;
            else t <= t + 1; end if;
          when COUNT =>
            if sync(1) = '0' then
              cm <= dist; ok <= '1'; done <= '1'; state <= IDLE;
            elsif t = TIMEOUT then ok <= '0'; done <= '1'; state <= IDLE;
            else
              t <= t + 1;
              if sub = CM_CYC - 1 then
                sub <= 0;
                if dist /= 255 then dist <= dist + 1; end if;
              else sub <= sub + 1; end if;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;
