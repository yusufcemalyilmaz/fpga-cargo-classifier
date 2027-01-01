# FPGA Cargo Size Classifier

![test](https://github.com/yusufcemalyilmaz/fpga-cargo-classifier/actions/workflows/test.yml/badge.svg)

Place a box on the rig and a BASYS3 measures its height, width and depth with four ultrasonic
sensors, computes the volume, and shows it on the 7-segment display with a Small / Medium / Large LED.
Pure VHDL: no processor, no Arduino.

![rig](rig.jpg)

*The rig built for my EEE102 term project at Bilkent University.*

The code here is a cleaned-up rewrite of that project, verified with a self-checking GHDL testbench.

## How it works

```mermaid
flowchart LR
  S[4 x HC-SR04] -->|echo| M[pulse timers<br/>1 per sensor]
  M --> C[H = 16 - top<br/>W = 31 - left - right<br/>D = 27 - back]
  C --> F{4 identical<br/>rounds?}
  F -->|yes| V[H x W x D]
  V --> O[7-segment volume<br/>S / M / L LEDs]
```

1. **One sensor pings at a time**, 20 ms apart, so one sensor never hears another's echo.
2. Each echo pulse is timed in hardware: 58 µs of pulse is 1 cm.
3. Each dimension is the empty-rig distance minus what the sensor now sees. Width uses two
   opposite sensors, so the box does not need to be centred.
4. The result is **locked only after four identical rounds**, so a hand or a moving box shows `----`.
5. Missing echoes and impossible values are rejected.

## Files

| File | What it does |
|---|---|
| `src/hcsr04.vhd` | 10 µs trigger, echo synchroniser, distance in cm, timeout |
| `src/cargo_top.vhd` | sensor scheduler, dimension maths, stability filter, classifier |
| `src/seg7_dec.vhd` | binary to decimal and display multiplexing |
| `sim/tb_cargo.vhd` | behavioural sensors: three box sizes and an empty rig |
| `basys3.xdc` | pin constraints |

## Outputs and settings

| Output | Meaning |
|---|---|
| Display | volume in cm³, `----` while not locked |
| LED0 / LED1 / LED2 | Small (≤ 250) / Medium (≤ 1000) / Large |
| LED8–12 | measured height in cm (binary) |
| LED15 | result locked |

Rig dimensions (`TOP_CM`, `SPAN_CM`, `BACK_CM`) and class limits are generics in `cargo_top`.

## Wiring

![wiring](wiring.jpg)

Sensors: 0 top, 1 left, 2 right, 3 depth (pins in `basys3.xdc`). Power the HC-SR04 from 5 V and
drop each **echo** line to 3.3 V with a 1 kΩ / 2 kΩ divider.

## Run

```bash
ghdl -a --std=08 src/hcsr04.vhd src/seg7_dec.vhd src/cargo_top.vhd sim/tb_cargo.vhd
ghdl -e --std=08 tb_cargo && ghdl -r --std=08 tb_cargo
```

For the board: add `src/` and `basys3.xdc` to a Vivado project (part `xc7a35tcpg236-1`), top `cargo_top`.

## Limits

1 cm resolution, box faces should be roughly square to the sensors, and soft or angled surfaces
scatter ultrasound and may not register.
