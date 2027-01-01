-- Automated cargo size classifier: four HC-SR04 sensors -> H, W, D -> volume + S/M/L.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity cargo_top is
  generic (
    CLK_HZ   : positive := 100_000_000;
    -- empty-rig distances in cm (calibrate to your frame)
    TOP_CM   : natural := 16;   -- top sensor to floor
    SPAN_CM  : natural := 31;   -- left sensor to right sensor
    BACK_CM  : natural := 27;   -- depth sensor to back stop
    SMALL_MAX: natural := 250;  -- cm^3
    MEDIUM_MAX : natural := 1000;
    STABLE_N : positive := 4);  -- identical rounds needed to lock
  port (
    clk, reset : in std_logic;
    echo : in  std_logic_vector(3 downto 0);   -- 0 top, 1 left, 2 right, 3 depth
    trig : out std_logic_vector(3 downto 0);
    led  : out std_logic_vector(15 downto 0);
    seg  : out std_logic_vector(6 downto 0);
    an   : out std_logic_vector(3 downto 0));
end entity;

architecture rtl of cargo_top is
  constant GAP : positive := CLK_HZ / 50;  -- 20 ms between pings: no crosstalk
  type cm_array is array (0 to 3) of unsigned(7 downto 0);
  type state_t is (PAUSE, FIRE, WAIT_DONE, EVALUATE, MULTIPLY_1, MULTIPLY_2);
  signal state : state_t := PAUSE;
  signal meas, cm : cm_array := (others => (others => '0'));
  signal good  : std_logic_vector(3 downto 0) := "0000";
  signal start, done, ok : std_logic_vector(3 downto 0) := "0000";
  signal idx   : natural range 0 to 3 := 0;
  signal timer : natural range 0 to GAP := 0;
  signal h, w, d, ph, pw, pd : natural range 0 to 255 := 0;
  signal area  : natural range 0 to 65535 := 0;
  signal volume: natural range 0 to 16383 := 0;
  signal streak: natural range 0 to STABLE_N := 0;
  signal locked: std_logic := '0';
begin
  sensors : for i in 0 to 3 generate
    s : entity work.hcsr04
      generic map (CLK_HZ => CLK_HZ)
      port map (clk => clk, rst => reset, start => start(i), echo => echo(i),
                trig => trig(i), done => done(i), ok => ok(i), cm => meas(i));
  end generate;

  process (clk)
    variable vh, vw, vd : integer;
  begin
    if rising_edge(clk) then
      start <= "0000";
      if reset = '1' then
        state <= PAUSE; idx <= 0; timer <= 0; streak <= 0; locked <= '0';
        volume <= 0; h <= 0; w <= 0; d <= 0; good <= "0000";
      else
        case state is
          when PAUSE =>
            if timer = GAP then timer <= 0; state <= FIRE;
            else timer <= timer + 1; end if;
          when FIRE =>
            start(idx) <= '1'; state <= WAIT_DONE;
          when WAIT_DONE =>
            if done(idx) = '1' then
              cm(idx) <= meas(idx); good(idx) <= ok(idx);
              if idx = 3 then idx <= 0; state <= EVALUATE;
              else idx <= idx + 1; state <= PAUSE; end if;
            end if;
          when EVALUATE =>
            vh := TOP_CM  - to_integer(cm(0));
            vw := SPAN_CM - to_integer(cm(1)) - to_integer(cm(2));
            vd := BACK_CM - to_integer(cm(3));
            if good = "1111" and vh > 1 and vw > 1 and vd > 1
               and vh <= 16 and vw <= 31 and vd <= 27 then
              h <= vh; w <= vw; d <= vd;
              ph <= vh; pw <= vw; pd <= vd;
              if vh = ph and vw = pw and vd = pd then
                if streak < STABLE_N then streak <= streak + 1; end if;
              else streak <= 1; locked <= '0'; end if;
              state <= MULTIPLY_1;
            else                              -- nothing (or nonsense) on the rig
              streak <= 0; locked <= '0'; volume <= 0;
              h <= 0; w <= 0; d <= 0; ph <= 0; pw <= 0; pd <= 0;
              state <= PAUSE;
            end if;
          when MULTIPLY_1 =>
            area <= h * w; state <= MULTIPLY_2;
          when MULTIPLY_2 =>
            if streak >= STABLE_N and locked = '0' then
              volume <= area * d; locked <= '1';
            end if;
            state <= PAUSE;
        end case;
      end if;
    end if;
  end process;

  -- LED15 = locked, LED2..0 = size class (S, M, L), LED12..8 = height
  led(15) <= locked;
  led(14 downto 13) <= "00";
  led(12 downto 8) <= std_logic_vector(to_unsigned(h, 5));
  led(7 downto 3) <= "00000";
  led(0) <= '1' when locked = '1' and volume <= SMALL_MAX else '0';
  led(1) <= '1' when locked = '1' and volume > SMALL_MAX and volume <= MEDIUM_MAX else '0';
  led(2) <= '1' when locked = '1' and volume > MEDIUM_MAX else '0';

  disp : entity work.seg7_dec
    port map (clk => clk, value => volume, show => locked, seg => seg, an => an);
end architecture;
