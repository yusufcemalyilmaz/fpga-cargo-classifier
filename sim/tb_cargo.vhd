library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
entity tb_cargo is end entity;
architecture sim of tb_cargo is
  signal clk : std_logic := '0';
  signal reset : std_logic := '1';
  signal echo, trig : std_logic_vector(3 downto 0) := "0000";
  signal led : std_logic_vector(15 downto 0);
  signal seg : std_logic_vector(6 downto 0);
  signal an : std_logic_vector(3 downto 0);
  type dist_t is array (0 to 3) of natural;
  signal dist : dist_t := (16, 31, 31, 27);
  signal finished : boolean := false;
begin
  clk <= not clk after 500 ns when not finished else '0';   -- 1 MHz sim clock
  dut : entity work.cargo_top generic map (CLK_HZ => 1_000_000)
    port map (clk, reset, echo, trig, led, seg, an);

  sensors : for i in 0 to 3 generate
    process begin
      wait until falling_edge(trig(i));
      wait for 200 us;
      echo(i) <= '1'; wait for dist(i) * 58 us; echo(i) <= '0';
    end process;
  end generate;

  process
    procedure box(h, w, d : natural; leds : std_logic_vector(2 downto 0); name : string) is
    begin
      dist <= (16 - h, (31 - w) / 2, (31 - w) - (31 - w) / 2, 27 - d);
      wait for 1500 ms;
      assert led(15) = '1' and led(2 downto 0) = leds and to_integer(unsigned(led(12 downto 8))) = h
        report name & " wrong" severity failure;
      assert << signal .tb_cargo.dut.volume : natural range 0 to 16383 >> = h * w * d
        report name & " volume wrong" severity failure;
      report name & ": " & integer'image(h*w*d) & " cm^3 ok";
    end procedure;
  begin
    wait for 10 us; reset <= '0';
    box(6, 6, 6, "001", "small");
    box(8, 10, 9, "010", "medium");
    box(12, 15, 14, "100", "large");
    dist <= (16, 16, 15, 27); wait for 500 ms;     -- empty rig
    assert led(15) = '0' report "empty rig should not lock" severity failure;
    report "ALL TESTS PASSED";
    finished <= true; wait;
  end process;
end architecture;
