#!/usr/bin/env bash
# Simulates a netlist made by LibreLane against answers from the Rust model.
#   tb/run_netlist.sh DESIGN NETLIST.v CELLS_FOLDER
# CELLS_FOLDER is sky130A/libs.ref/sky130_fd_sc_hd/verilog in the PDK.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DESIGN=$1 NETLIST=$(realpath "$2") CELLS=$(realpath "$3")
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
(cd "$ROOT/model" && CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-target} cargo run -q --release --bin netlist_vectors) > "$TMP/vectors.txt"
iverilog -g2012 -DFUNCTIONAL -DUNIT_DELAY='#1' "-DDUT=$DESIGN" "-DNAME=\"$DESIGN\"" -o "$TMP/sim" \
    "$ROOT/tb/netlist_tb.sv" "$NETLIST" "$CELLS/primitives.v" "$CELLS/sky130_fd_sc_hd.v"
cd "$TMP" && vvp -n sim | grep -v '\$finish'
