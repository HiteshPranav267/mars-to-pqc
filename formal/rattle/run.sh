#!/bin/bash
# Verifies the whole program, then runs it and saves its answers.
# Usage, in Linux or WSL:  RATTLE=/path/to/repository/rattle bash run.sh
set -euo pipefail
cd "$(dirname "$0")"
rattle=${RATTLE:?set RATTLE to the rattle folder inside the Rattle repository}
# A normal build checks every proof and fails otherwise. There is no --unproved here.
bazel build --override_module=rattle="$rattle" //:rm13
axioms=$(find -L bazel-bin -maxdepth 1 -name 'rm13.verdict.axioms')
if [ -n "$axioms" ] && [ -s "$axioms" ]; then echo "axioms used:"; cat "$axioms"; else echo "no axioms used"; fi
mkdir -p results
bazel-bin/rm13 > results/answers.txt
echo "verified. $(wc -l < results/answers.txt) answers saved in results/answers.txt"
