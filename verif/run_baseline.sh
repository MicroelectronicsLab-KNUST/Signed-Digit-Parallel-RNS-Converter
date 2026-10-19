#!/usr/bin/env bash
# Build and run tb_baseline_krstic for n=4..10 with Verilator.
# Generate vectors first (python gen_vectors_baseline.py), then run inside a
# container from the repository root, e.g. (Git Bash on Windows):
#   MSYS_NO_PATHCONV=1 docker run --rm -v "$(pwd -W)":/work -w /work/verif \
#       --entrypoint bash verilator/verilator:v5.028 run_baseline.sh
set -u
cd "$(dirname "$0")"
RTL=../rtl/baseline_krstic.sv
NS=${NS:-"4 5 6 7 8 9 10"}
OUT=results_baseline.txt
verilator --version | tee "$OUT"
echo "RTL: $RTL  sha256: $(sha256sum "$RTL" | cut -d' ' -f1)" | tee -a "$OUT"
status=0
for n in $NS; do
    obj=build/base_n$n
    rm -rf "$obj"
    verilator --binary --timing -Wno-fatal -Wno-WIDTH -GN=$n \
        --top-module tb_baseline_krstic -Mdir "$obj" -o sim \
        "$RTL" tb_baseline_krstic.sv > "build_base_n$n.log" 2>&1 \
        || { echo "N=$n BUILD FAILED (see build_base_n$n.log)" | tee -a "$OUT"; status=1; continue; }
    "$obj/sim" +VEC=vectors/base_n$n.hex +NVEC=$(cat vectors/base_n$n.count) | tee -a "$OUT"
    grep -q "RESULT N=$n .* PASS" "$OUT" || status=1
done
echo "OVERALL: $([ $status -eq 0 ] && echo PASS || echo FAIL)" | tee -a "$OUT"
exit $status
