#!/usr/bin/env bash
# RTL simulation of both ALUs. Waveforms: gtkwave sim/alu8_rca.vcd
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p sim
for a in rca cla; do
  src="tb/tb_alu8.v rtl/adder_$a.v rtl/alu8_$a.v"
  iverilog -g2005-sv -DDUT=alu8_$a -o sim/$a.full $src        # exhaustive
  vvp -n sim/$a.full | tee sim/rtl_$a.log
  iverilog -g2005-sv -DQUICK -DVCD="\"sim/alu8_$a.vcd\"" -DDUT=alu8_$a -o sim/$a.quick $src
  vvp -n sim/$a.quick >/dev/null                              # short run, with VCD
done
