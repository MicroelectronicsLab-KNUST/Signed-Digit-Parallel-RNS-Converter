#!/usr/bin/env bash
# Verify baseline_krstic_signed with the signed converter's own testbench and
# vectors (tb_forward_converter.sv, vectors/vec_n<N>.hex from gen_vectors.py):
# golden vectors over the full 3n-bit signed word, plus an exhaustive sweep for n <= 8.
# Run inside verilator/verilator:v5.028 from the repository root, as run.sh.
set -u
cd "$(dirname "$0")"
RTL="../rtl/baseline_krstic.sv krstic_signed_as_fc.sv"
NS=${NS:-"4 5 6 7 8 9 10"}
OUT=results_baseline_signed.txt
verilator --version | tee "$OUT"
echo "RTL: ../rtl/baseline_krstic.sv  sha256: $(sha256sum ../rtl/baseline_krstic.sv | cut -d' ' -f1)" | tee -a "$OUT"
status=0
for n in $NS; do
    obj=build/sbase_n$n
    rm -rf "$obj"
    verilator --binary --timing -Wno-fatal -Wno-WIDTH -GN=$n \
        --top-module tb_forward_converter -Mdir "$obj" -o sim \
        $RTL tb_forward_converter.sv > "build_sbase_n$n.log" 2>&1 \
        || { echo "N=$n BUILD FAILED (see build_sbase_n$n.log)" | tee -a "$OUT"; status=1; continue; }
    "$obj/sim" +VEC=vectors/vec_n$n.hex +NVEC=$(cat vectors/vec_n$n.count) | tee -a "$OUT"
    grep -q "RESULT N=$n .* PASS" "$OUT" || status=1
done
echo "OVERALL: $([ $status -eq 0 ] && echo PASS || echo FAIL)" | tee -a "$OUT"
exit $status
