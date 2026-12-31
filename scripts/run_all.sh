#!/usr/bin/env bash
# All LibreLane runs for the CEP. Start this inside the LibreLane nix-shell.
# Usage: scripts/run_all.sh [rca|cla]   (architecture for the B and C sweeps)
# DRC, LVS and antenna steps are off in librelane/config_*.json.
set -euo pipefail
cd "$(dirname "$0")/../librelane"
arch=${1:-rca}
run() {  # tag, architecture, extra overrides...
  local tag=$1 a=$2; shift 2
  [ -f "runs/$tag/final/metrics.json" ] && { echo "== $tag already done"; return; }
  echo "== $tag"
  librelane --run-tag "$tag" --overwrite "$@" "config_$a.json"
}
# Experiment A (also the 20 ns / 50 % point of B and C)
run rca_20ns_u50 rca
run cla_20ns_u50 cla
# Experiment B: clock period only
run ${arch}_10ns_u50 $arch -c CLOCK_PERIOD=10
run ${arch}_40ns_u50 $arch -c CLOCK_PERIOD=40
# Experiment C: core utilization only
run ${arch}_20ns_u40 $arch -c FP_CORE_UTIL=40
run ${arch}_20ns_u60 $arch -c FP_CORE_UTIL=60
python3 ../scripts/collect.py "$arch" | tee ../results.md
