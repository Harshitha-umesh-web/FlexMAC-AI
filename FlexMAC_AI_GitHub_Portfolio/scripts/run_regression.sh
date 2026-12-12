#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mode="${1:-gated}"
case "$mode" in gated|ungated) ;; *) echo "Usage: bash scripts/run_regression.sh [gated|ungated]"; exit 2;; esac
cd "$ROOT/variants/$mode"
python3 scripts/generate_final_vectors.py
mkdir -p sim/hw_golden
cd sim/hw_golden
xrun -64bit -sv ../../rtl/mac_pe.sv ../../rtl/matrix4x4.sv ../../rtl/activation_unit.sv ../../rtl/flexmac_top.sv ../../tb/tb_hw_golden.sv -top tb_hw_golden -l regression.log
grep -Eq 'Passed Cases *: *1008' regression.log
grep -Eq 'Failed Cases *: *0' regression.log
grep -Eq 'Total Errors *: *0' regression.log
