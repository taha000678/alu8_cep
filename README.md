# 8-bit ALU: RCA versus CLA, SKY130, LibreLane

Latency is two enabled clock edges: inputs are registered on the first, and the
result and flags are registered on the second. `rst` is synchronous, active high,
and overrides `en`. With `en` low every register holds. Z resets to 1 because the
result register resets to zero.

1. `scripts/sim_rtl.sh` runs the self-checking RTL simulation (iverilog).
   View waveforms with `gtkwave sim/alu8_rca.vcd`.
2. `scripts/run_all.sh rca`, inside the LibreLane nix-shell, does all six
   LibreLane runs and writes `results.md`.
3. `scripts/sim_gate.sh rca librelane/runs/rca_20ns_u50/final/nl/alu8_rca.nl.v <PDK dir>`
   repeats the test on the mapped netlist. The PDK dir is the one containing `sky130A`.

Magic/KLayout DRC, Netgen LVS and the antenna steps are off in
`librelane/config_*.json`. The CEP (Task 7) requires DRC and LVS results. To run
them, set `RUN_MAGIC_DRC`, `RUN_KLAYOUT_DRC` and `RUN_LVS` to `true`.
