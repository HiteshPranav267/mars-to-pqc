#!/usr/bin/env bash
# Runs a decoder through LibreLane for SKY130 HD.
#   asic/run.sh synth  DESIGN PERIOD_NS   synthesis and timing before layout
#   asic/run.sh layout DESIGN PERIOD_NS   everything, up to GDS, DRC and LVS
# DESIGN is rm_decoder_parallel, rm_decoder_butterfly or rm_decoder_correlator.
# Needs Docker. Settings you can change from outside:
#   WORK      where the runs are kept
#   PDK_ROOT  folder or Docker volume for the SKY130 files, downloaded on first use
#   DOCKER_ARGS  limits for the container, for example "--cpus 3 --memory 4g"
set -euo pipefail
IMAGE=ghcr.io/librelane/librelane:3.0.19
MODE=$1 DESIGN=$2 PERIOD=$3
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${WORK:-$HOME/ece-work/mars/asic}
PDK_ROOT=${PDK_ROOT:-$HOME/.ciel}
DOCKER_ARGS=${DOCKER_ARGS:---cpus 3 --memory 4g}

RUN=$DESIGN-$MODE-$PERIOD
rm -rf "${WORK:?}/$RUN"
mkdir -p "$WORK/$RUN/asic"
[[ $PDK_ROOT != */* ]] || mkdir -p "$PDK_ROOT"  # a name without a slash is a Docker volume
cp -r "$HERE/../rtl" "$WORK/$RUN/"
cp "$HERE/config.yaml" "$WORK/$RUN/asic/"

STOP=()
[[ $MODE == synth ]] && STOP=(--to OpenROAD.STAPrePNR)
# shellcheck disable=SC2086  (DOCKER_ARGS is meant to split into words)
docker run --rm $DOCKER_ARGS -v "$WORK/$RUN:/work" -v "$PDK_ROOT:/pdk" -w /work/asic "$IMAGE" \
    librelane --pdk-root /pdk --pdk sky130A --scl sky130_fd_sc_hd --run-tag run --overwrite "${STOP[@]}" \
    -c "DESIGN_NAME=$DESIGN" -c "CLOCK_PERIOD=$PERIOD" config.yaml
