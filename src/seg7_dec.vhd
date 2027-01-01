-- 0..9999 on the BASYS3 display (dashes while not locked). Sequential binary->BCD.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity seg7_dec is
  port (clk : in std_logic;
        value : in natural range 0 to 16383;
        show : in std_logic;
        seg : out std_logic_vector(6 downto 0);   -- a..g = seg(0)..seg(6), active low
        an  : out std_logic_vector(3 downto 0));
end entity;

architecture rtl of seg7_dec is
  signal refresh : unsigned(17 downto 0) := (others => '0');
  signal rest : natural range 0 to 16383 := 0;
  signal th, hu, te : natural range 0 to 9 := 0;
  signal d3, d2, d1, d0 : natural range 0 to 9 := 0;
  signal digit : natural range 0 to 9;
  signal sel : natural range 0 to 3;
  type rom_t is array (0 to 9) of std_logic_vector(6 downto 0);  -- "gfedcba"
  constant ROM : rom_t := ("1000000","1111001","0100100","0110000","0011001",
                           "0010010","0000010","1111000","0000000","0010000");
begin
  process (clk) begin
    if rising_edge(clk) then
      refresh <= refresh + 1;
      if rest >= 1000 and th < 9 then rest <= rest - 1000; th <= th + 1;
      elsif rest >= 100 and hu < 9 then rest <= rest - 100; hu <= hu + 1;
      elsif rest >= 10 and te < 9 then rest <= rest - 10; te <= te + 1;
      else
        d3 <= th; d2 <= hu; d1 <= te;
        if rest < 10 then d0 <= rest; else d0 <= 9; end if;
        th <= 0; hu <= 0; te <= 0;
        if value > 9999 then rest <= 9999; else rest <= value; end if;
      end if;
    end if;
  end process;

  sel <= to_integer(refresh(17 downto 16));
  with sel select digit <= d0 when 0, d1 when 1, d2 when 2, d3 when others;
  with sel select an <= "1110" when 0, "1101" when 1, "1011" when 2, "0111" when others;
  seg <= ROM(digit) when show = '1' else "0111111";
end architecture;
