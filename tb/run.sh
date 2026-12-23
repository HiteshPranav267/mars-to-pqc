#!/usr/bin/env bash
# Checks the RTL against the Rust model with Verilator. Run in Linux or WSL.
#   tb/run.sh         quick checks
#   tb/run.sh full    also every 32-bit word (parallel) and every 0-7 error pattern (the other two)
# Uses 4 processes. Build files go to $BUILD (default: ~/ece-work/mars/tb).
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
BUILD=${BUILD:-$HOME/ece-work/mars/tb}
mkdir -p "$BUILD"

(cd model && CARGO_TARGET_DIR="$BUILD/rust" cargo rustc -q --release --lib --crate-type staticlib)
LIB=$BUILD/rust/release/libmars_to_pqc.a

# build NAME TOP TESTBENCH M COPIES
build() {
    local params=(-GM="$4")
    [[ $2 == rm_decoder_* ]] && params+=(-GCOPIES="$5")
    [[ $2 == rm13_decoder ]] && params=()
    verilator --cc --exe --build -O3 -Wall --prefix Vdut --top-module "$2" "${params[@]}" \
        -I"$ROOT/rtl" -CFLAGS "-O3 -march=native -DRM_M=$4 -DDUT_NAME='\"$2\"' -D$2" \
        -LDFLAGS "$LIB" --Mdir "$BUILD/$1" $([[ $3 == steps_tb.cpp ]] && echo --public-flat-rw) "$ROOT/rtl/$2.sv" "$ROOT/tb/$3" > "$BUILD/$1.log" 2>&1 ||
        { cat "$BUILD/$1.log"; return 1; }
}

jobs_=()
start() { "$@" & jobs_+=($!); }
finish() { for j in "${jobs_[@]}"; do wait "$j"; done; jobs_=(); }  # stops the script on failure

start build steps_butterfly rm_decoder_butterfly steps_tb.cpp 5 1
start build steps_correlator rm_decoder_correlator steps_tb.cpp 5 1
start build rm13 rm13_decoder rm13_tb.cpp 3 1
finish
for m in 3 5 7; do start build "enc$m" rm_encoder encoder_tb.cpp "$m" 1; done
finish
for d in parallel butterfly correlator; do start build "$d" "rm_decoder_$d" decoder_tb.cpp 5 1; done
finish
for d in parallel butterfly correlator; do start build "hqc_$d" "rm_decoder_$d" hqc_tb.cpp 7 3; done
finish

for m in 3 5 7; do "$BUILD/enc$m/Vdut"; done
"$BUILD/rm13/Vdut"
"$BUILD/steps_butterfly/Vdut"
"$BUILD/steps_correlator/Vdut"
for d in parallel butterfly correlator; do
    start "$BUILD/$d/Vdut" random 200000
done
finish
for d in parallel butterfly correlator; do start "$BUILD/$d/Vdut" errors 0 3; done
finish
for d in parallel butterfly correlator; do
    echo "rm_decoder_$d, HQC-1 size:"
    "$BUILD/hqc_$d/Vdut" "$ROOT/model/tests/hqc/hqc-1.txt" 5000
done

if [[ ${1:-} == full ]]; then
    for s in 0 1 2 3; do start "$BUILD/parallel/Vdut" all $s 4; done
    finish
    for d in correlator butterfly; do
        for s in 0 1 2 3; do start "$BUILD/$d/Vdut" errors 4 7 $s 4; done
        finish
    done
fi
echo "all checks passed"
