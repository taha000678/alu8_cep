#!/usr/bin/env bash
# Gate-level simulation. Usage: scripts/sim_gate.sh <rca|cla> <netlist.v> <pdk dir containing sky130A>
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p sim
a=$1; nl=$2; v="$3/sky130A/libs.ref/sky130_fd_sc_hd/verilog"
iverilog -g2005-sv -DFUNCTIONAL -DUNIT_DELAY='#0' -DQUICK -DDUT=alu8_$a \
  -o sim/$a.gate tb/tb_alu8.v "$nl" "$v/primitives.v" "$v/sky130_fd_sc_hd.v"
vvp -n sim/$a.gate | tee "sim/gate_$a.log"
