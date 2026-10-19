#!/usr/bin/env bash
# Verify the reverse converters (rtl/reverse_gallaher.sv) for n=4..10, signed and
# unsigned. Needs vectors/vec_n<N>.hex (gen_vectors.py) and vectors/base_n<N>.hex
# (gen_vectors_baseline.py). Run inside verilator/verilator:v5.028 from the
# repository root, as run.sh.
set -u
cd "$(dirname "$0")"
NS=${NS:-"4 5 6 7 8 9 10"}
OUT=results_reverse.txt
verilator --version | tee "$OUT"
for f in ../rtl/reverse_gallaher.sv ../rtl/forward_converter.sv ../rtl/baseline_krstic.sv; do
    echo "RTL: $f  sha256: $(sha256sum "$f" | cut -d' ' -f1)" | tee -a "$OUT"
done
status=0
for s in 1 0; do
    for n in $NS; do
        if [ $s -eq 1 ]; then FWD=../rtl/forward_converter.sv; VEC=vectors/vec_n$n; else FWD=../rtl/baseline_krstic.sv; VEC=vectors/base_n$n; fi
        obj=build/rev_s${s}_n$n
        rm -rf "$obj"
        verilator --binary --timing -Wno-fatal -Wno-WIDTH -GN=$n -GSIGNED=$s \
            --top-module tb_reverse -Mdir "$obj" -o sim \
            ../rtl/reverse_gallaher.sv "$FWD" tb_reverse.sv > "build_rev_s${s}_n$n.log" 2>&1 \
            || { echo "N=$n SIGNED=$s BUILD FAILED (see build_rev_s${s}_n$n.log)" | tee -a "$OUT"; status=1; continue; }
        "$obj/sim" +VEC=$VEC.hex +NVEC=$(cat $VEC.count) | tee -a "$OUT"
        grep -q "RESULT N=$n SIGNED=$s .* PASS" "$OUT" || status=1
        rm -rf "$obj"
    done
done
echo "OVERALL: $([ $status -eq 0 ] && echo PASS || echo FAIL)" | tee -a "$OUT"
exit $status
