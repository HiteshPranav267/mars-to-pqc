#!/usr/bin/env bash
# Copies the raw reports worth keeping out of finished runs.
#   asic/collect.sh RUN_FOLDER...      each one is a folder that run.sh made
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
for folder in "$@"; do
    run=$folder/asic/runs/run
    out=$HERE/../docs/results/asic/$(basename "$folder")
    mkdir -p "$out"
    cp "$run"/*-yosys-synthesis/reports/stat.rpt "$out/synthesis_cells.rpt"
    cp "$run"/final/metrics.json "$out/"
    timing=$(ls -d "$run"/*-openroad-stapostpnr "$run"/*-openroad-staprepnr 2>/dev/null | head -1 || true)
    cp "$timing/summary.rpt" "$out/timing_all_corners.rpt"
    # The slowest path at the slow corner: the first one in the file.
    slow=$(ls "$timing"/max_ss_100C_1v60/max.rpt "$timing"/nom_ss_100C_1v60/max.rpt 2>/dev/null | head -1 || true)
    awk '/^Startpoint/ && ++paths == 2 { exit } { print }' "$slow" > "$out/slowest_path.rpt"
    cp "$run"/final/render/*.png "$out/layout.png" 2>/dev/null || true
done
