# 8-bit ALU: RCA versus CLA, SKY130, LibreLane

An 8-bit synchronous ALU in Verilog, taken from RTL to GDSII with open-source tools
on the SkyWater SKY130 process. It is built twice, once with a **ripple-carry adder
(RCA)** and once with a **carry-lookahead adder (CLA)**, so that the two can be
compared on power, performance and area.

![RCA layout in OpenROAD](docs/images/layout_openroad.png)

*The routed RCA version in OpenROAD, from the `rca_signoff` run.*

## Contents

1. [Status](#status)
2. [What the ALU does](#what-the-alu-does)
3. [Architecture](#architecture)
4. [Project files](#project-files)
5. [How to run it](#how-to-run-it)
6. [Verification](#verification)
7. [Physical implementation](#physical-implementation)
8. [Physical verification](#physical-verification)
9. [Experiments](#experiments)
10. [Limitations](#limitations)


## Status

| Item | RCA | CLA |
|---|---|---|
| RTL simulation, exhaustive | Pass, 0 errors | Pass, 0 errors |
| Gate-level simulation of a Yosys netlist (before layout) | Pass, 0 errors | Pass, 0 errors |
| Layout generated | Yes | To be recorded |
| DRC, LVS and antenna checks | Pass (`rca_signoff`) | To be recorded |
| Max slew | **Violations in the slow corner** | To be recorded |
| Experiments A, B and C | To be recorded from `results.md` | To be recorded from `results.md` |

## What the ALU does

| Opcode | Operation | Result | C flag |
|---|---|---|---|
| `000` | ADD | A + B | carry out |
| `001` | SUB | A − B | 1 = no borrow |
| `010` | AND | A & B | 0 |
| `011` | OR | A \| B | 0 |
| `100` | XOR | A ^ B | 0 |
| `101` | NOT | ~A | 0 |
| `110` | LSL | A shifted left by one | the old A[7] |
| `111` | LSR | A shifted right by one | the old A[0] |

**Other flags.** Z is 1 when the result is zero. N is bit 7 of the result. V is signed
overflow for ADD and SUB, and 0 for everything else.

**Ports**

| Port | Direction | Width | Purpose |
|---|---|---|---|
| `clk` | in | 1 | Clock, rising edge |
| `rst` | in | 1 | Synchronous reset, active high, overrides `en` |
| `en` | in | 1 | Enable; when low, every register holds its value |
| `a`, `b` | in | 8 each | Operands |
| `op` | in | 3 | Opcode |
| `y` | out | 8 | Result |
| `z`, `n`, `c`, `v` | out | 1 each | Flags |

**Latency** is two enabled clock edges. The first registers the inputs, and the second
registers the result and flags. A new operation can start on every clock. After reset,
Z is 1 because the result register is zero.

## Architecture

![Top-level block diagram](docs/images/block_diagram.png)

Both versions use this structure and differ only in the adder. There are 31 flip-flops:
19 for the inputs and 12 for the outputs. Subtraction reuses the adder as
A + ~B + 1, which is why the carry out means "no borrow". Signed overflow is the
carry into bit 7 XOR the carry out of bit 7.

### Version 1: ripple-carry adder

![Ripple-carry adder](docs/images/adder_rca.png)

Eight full adders in a chain. It is small and simple, but in the worst case a carry
has to travel through every bit.

### Version 2: carry-lookahead adder

![Carry-lookahead adder](docs/images/adder_cla.png)

Two 4-bit groups. Each works out its carries directly from the generate (`g`) and
propagate (`p`) signals, so the upper group doesn't wait for a carry to ripple through
the lower one.

### Expected differences

| | RCA | CLA |
|---|---|---|
| Logic levels to `sum[7]` | 16 | 8 |
| Hardware | Less | More, with wider gates |
| Switching | More glitching while the carry ripples | Less glitching, but more gates to switch |

The levels are counted from the Verilog equations, with every gate counted as one
level whatever its width. They are a prediction. Synthesis restructures the logic, so
the real gap can be much smaller.

## Project files

```text
alu8_cep/
├── rtl/
│   ├── adder_rca.v               ripple-carry adder
│   ├── adder_cla.v               carry-lookahead adder
│   ├── alu8_rca.v                ALU using the RCA
│   └── alu8_cla.v                ALU using the CLA
├── tb/tb_alu8.v                  self-checking testbench for both versions
├── librelane/
│   ├── config_rca.json           experiment runs: DRC, LVS and antenna off
│   ├── config_cla.json
│   ├── config_rca_signoff.json   the same design with those checks on
│   ├── config_cla_signoff.json
│   └── runs/                     created by LibreLane
├── scripts/
│   ├── sim_rtl.sh                RTL simulation
│   ├── sim_gate.sh               gate-level simulation
│   ├── run_all.sh                the six experiment runs
│   └── collect.py                fills the experiment tables
├── docs/images/                  figures used in this README
├── sim/                          created by the simulation scripts
└── results.md                    created by run_all.sh
```

## How to run it

![RTL-to-GDSII flow](docs/images/flow.png)

You need Linux or WSL2 with Nix, a LibreLane checkout (assumed here to be in
`~/librelane`), Icarus Verilog and GTKWave. Run every step from the `alu8_cep` folder.

**1. Simulate the RTL**

```bash
bash scripts/sim_rtl.sh
gtkwave sim/alu8_rca.vcd
```

**2. Enter a clean LibreLane shell**

```bash
nix-shell --pure ~/librelane/shell.nix
librelane --version
```

**3. Run the RCA layout with DRC, LVS and antenna checks**

```bash
cd librelane
librelane --run-tag rca_signoff --overwrite config_rca_signoff.json
cat runs/rca_signoff/*reportmanufacturability/manufacturability.rpt
cd ..
```

For the CLA, change `rca` to `cla` everywhere.

**4. Open the layout**

```bash
cd librelane
librelane --run-tag rca_signoff --flow OpenInKLayout config_rca_signoff.json
librelane --run-tag rca_signoff --flow OpenInOpenROAD config_rca_signoff.json
cd ..
```

**5. Run the experiments**

```bash
bash scripts/run_all.sh rca
```

This does six runs and writes the tables to `results.md`. It skips runs that have
already finished. The argument picks the version used for Experiments B and C.

**6. Simulate the final netlist**

Do this outside the clean shell, or wherever `iverilog` is available:

```bash
bash scripts/sim_gate.sh rca librelane/runs/rca_signoff/final/nl/alu8_rca.nl.v <PDK dir>
```

`<PDK dir>` is the folder that contains `sky130A`.

## Verification

The testbench compares every output with a reference model on every clock. The model
uses integer arithmetic, so it doesn't share the adder's structure.

| Test | What it covers |
|---|---|
| Reset | Reset with enable low, reset overriding enable, reset in mid-stream |
| Directed | 12 cases with answers worked out by hand: overflow, borrow, zero, shifted-out bits |
| Enable | Six disabled clocks while the inputs keep changing |
| Random | 2,000 clocks with random operations, disables and resets |
| Exhaustive | Every opcode with every A and B: 524,288 cases |

| Simulation | Checks | Errors |
|---|---|---|
| RTL, RCA | 526,350 | 0 |
| RTL, CLA | 526,350 | 0 |
| Gate-level, RCA (without the exhaustive test) | 2,061 | 0 |
| Gate-level, CLA (without the exhaustive test) | 2,061 | 0 |

The gate-level runs used netlists from a separate Yosys synthesis, with zero-delay cell
models. They check function, not timing. Step 6 above repeats the test on the final
LibreLane netlist.

![Simulation waveform](docs/images/waveform.png)

*Drawn from the simulation's VCD file; values are in hex. 12 + 34 is captured on one edge
and 46 appears on the next. While `en` is low the result holds, even though the
inputs change. The waiting 50 − 10 comes out once `en` returns.*

## Physical implementation

| Setting | Value |
|---|---|
| Clock period | 20 ns |
| Core utilization target | 50% |
| Aspect ratio | 1 |
| Power grid pitch | 25 µm, vertical and horizontal |
| Input and output delay | 4 ns each |
| Output load | 0.033442 pF |
| Clock uncertainty | 0.25 ns |
| Timing derate | 5% |

The first four are set in `librelane/config_*.json`. The rest come from LibreLane's
defaults, as printed in the OpenROAD log of `rca_signoff`.

The OpenROAD view at the top of this page shows the main parts of the layout:

- **Cyan, horizontal (met5) and pink, vertical (met4):** the power grid, in pairs for
  power and ground.
- **Red, horizontal (met1):** the supply rails along the cell rows, plus short wires.
- **Green, vertical (met2):** signal routing and the pins on the top and bottom edges.
- **Pale green, horizontal (met3):** signal routing and the pins on the left and right edges.

Measured against the scale bar, the core is roughly 67 × 66 µm.

![RCA layout in KLayout](docs/images/layout_klayout.png)

*The final RCA GDSII in KLayout. This is the full mask data, including the transistor
layers inside each cell, and it uses different colors from OpenROAD.*

### Timing

![Hold timing report](docs/images/hold_timing_openroad.png)

*Hold paths in OpenROAD, sorted by slack, after routing and with extracted parasitics.*

The smallest hold slack shown is **+0.352 ns** in the typical corner
(`nom_tt_025C_1v80`: 25 °C, 1.80 V). That is positive, so these paths meet hold. It
is one corner only, and the final timing claim should use the worst setup and hold slack
over all corners, from `runs/rca_signoff/final/metrics.json`.

## Physical verification

![Antenna, LVS and DRC summary](docs/images/signoff_summary.png)

*Summary from the `rca_signoff` run.*

| Check | Tool | What it proves | RCA |
|---|---|---|---|
| Antenna | OpenROAD | Long wires won't damage transistor gates during manufacturing | Pass |
| LVS | Netgen | The layout matches the netlist | Pass |
| DRC | Magic and KLayout | The shapes follow the SKY130 design rules | Pass |

**Open issue: max slew.** The same run reports max slew violations at 100 °C and 1.60 V
(`max_ss`, `min_ss` and `nom_ss`). Some signals switch more slowly there than the
library limit allows. This is separate from DRC and LVS, and it needs to be fixed or
explained in the report.

## Experiments

| Experiment | What changes | What stays fixed |
|---|---|---|
| A: architecture | RCA or CLA | 20 ns, 50% utilization |
| B: clock period | 10, 20 or 40 ns | One architecture, 50% utilization |
| C: core utilization | 40%, 50% or 60% | One architecture, 20 ns |

The runs are named by their settings, so `rca_10ns_u50` is the RCA at 10 ns and 50%.

<!-- Paste the three tables from results.md here. -->
**Results:** not recorded here yet. They come from `results.md` after step 5. The choice
between RCA and CLA should be made from those numbers.

How to read them:

- **Slack** is the worst over all corners.
- **Critical path** is the clock period minus the worst register-to-register setup slack,
  so it includes setup time and clock uncertainty.
- **Maximum frequency** is estimated from that path. It is not a measurement of silicon.
- **Power** is OpenSTA's estimate with default switching activity, not activity from the
  simulation.
- **Routing congestion** has to be read from the global routing log in each run folder.
- **DRC violations** show as "not run", because these runs have DRC off to save time. To
  fill that row, run 40% and 60% with the signoff config, for example with
  `-c FP_CORE_UTIL=40` and its own run tag.

## Limitations

- This is a core-only educational layout. It has no pad ring or I/O cells and is not
  ready for fabrication.
- The recorded DRC, LVS and antenna pass covers only the RCA at 20 ns and 50%.
- The gate-level simulation doesn't model cell or wire delays.

