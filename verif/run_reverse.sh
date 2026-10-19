#!/usr/bin/env bash
# Verify the reverse converters for n=4..10: reverse_signed, reverse_piestrak_signed,
# reverse_gallaher_unsigned
# (rtl/reverse_gallaher.sv) and reverse_piestrak (rtl/reverse_piestrak.sv). Needs vectors/vec_n<N>.hex (gen_vectors.py) and vectors/base_n<N>.hex
# (gen_vectors_baseline.py). Run inside verilator/verilator:v5.028 from the
# repository root, as run.sh.
set -u
cd "$(dirname "$0")"
NS=${NS:-"4 5 6 7 8 9 10"}
OUT=results_reverse.txt
verilator --version | tee "$OUT"
for f in ../rtl/reverse_gallaher.sv ../rtl/reverse_piestrak.sv ../rtl/forward_converter.sv ../rtl/baseline_krstic.sv; do
    echo "RTL: $f  sha256: $(sha256sum "$f" | cut -d' ' -f1)" | tee -a "$OUT"
done
status=0
# configurations: "SIGNED PIESTRAK"
for cfg in "1 0" "1 1" "0 0" "0 1"; do
    set -- $cfg; s=$1; p=$2
    for n in $NS; do
        if [ $s -eq 1 ]; then FWD=../rtl/forward_converter.sv; VEC=vectors/vec_n$n; else FWD=../rtl/baseline_krstic.sv; VEC=vectors/base_n$n; fi
        obj=build/rev_s${s}p${p}_n$n
        rm -rf "$obj"
        echo "--- N=$n SIGNED=$s PIESTRAK=$p" | tee -a "$OUT"
        verilator --binary --timing -Wno-fatal -Wno-WIDTH -GN=$n -GSIGNED=$s -GPIESTRAK=$p \
            --top-module tb_reverse -Mdir "$obj" -o sim \
            ../rtl/reverse_gallaher.sv ../rtl/reverse_piestrak.sv "$FWD" tb_reverse.sv > "build_rev_s${s}p${p}_n$n.log" 2>&1 \
            || { echo "N=$n SIGNED=$s PIESTRAK=$p BUILD FAILED (see build_rev_s${s}p${p}_n$n.log)" | tee -a "$OUT"; status=1; continue; }
        "$obj/sim" +VEC=$VEC.hex +NVEC=$(cat $VEC.count) > "$obj/out.txt"
        tee -a "$OUT" < "$obj/out.txt"
        grep -q "RESULT N=$n SIGNED=$s .* PASS" "$obj/out.txt" || status=1
        rm -rf "$obj"
    done
done
echo "OVERALL: $([ $status -eq 0 ] && echo PASS || echo FAIL)" | tee -a "$OUT"
exit $status
