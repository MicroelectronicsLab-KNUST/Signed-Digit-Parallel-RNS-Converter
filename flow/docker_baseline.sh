#!/usr/bin/env bash
# Run the baseline sweep inside the OpenLane 2.3.10 container on a Docker-volume
# copy of the repository (not on the Windows bind mount), then extract metrics.
# From the repository root (Git Bash on Windows):
#   MSYS_NO_PATHCONV=1 docker run --rm -v "$(pwd -W)":/src -v ol-work:/w -v ol-pdk:/pdk \
#       --entrypoint bash ghcr.io/efabless/openlane2:2.3.10 /src/flow/docker_baseline.sh [--d1] [N ...]
# Runs persist in /w/base/flow/runs; only results/*_metrics.csv (baseline_*, reverse_*) is written back.
set -eu
PDK_ROOT=/pdk/volare/sky130/versions/0fe599b2afb6708d281543108caf8310912f54af
W=/w/base
mkdir -p "$W/flow/runs"
rm -rf "$W/rtl"
cp -r /src/rtl "$W/rtl"
cp /src/flow/config_baseline.json /src/flow/sweep_baseline.py /src/flow/extract_baseline_metrics.py "$W/flow/"
cd "$W/flow"
status=0
python3 sweep_baseline.py --pdk-root "$PDK_ROOT" "$@" || status=$?
cd "$W"
mkdir -p results
python3 flow/extract_baseline_metrics.py && cp results/*_metrics.csv /src/results/
exit $status
