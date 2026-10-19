"""Write golden test vectors for tb_baseline_krstic.sv (unsigned inputs).

One file per n: vectors/base_n<N>.hex, one $readmemh word per line, packed as
    {x[3n-1:0], r_m1[n-1:0], r_0[n-1:0], r_1[n:0], r_1dim[n:0]}   (7n+2 bits)
with r_1dim = <x-1>_{2^n+1} (diminished-1 channel). Residues come from
ref_model.golden. Inputs are 0..M-1 (the encoder's unsigned range), exhaustive for
n <= EXHAUSTIVE_MAX_N, otherwise edge values plus N_RANDOM seeded random inputs.
vectors/base_n<N>.count holds the number of vectors.
"""
import os
import random
import sys

from ref_model import dyn_range, golden

EXHAUSTIVE_MAX_N = 7
N_RANDOM = 1_000_000
SEED = 2016


def pack(x, n):
    rm1, r0, rp1 = golden(x, n)
    rdim = golden(x - 1, n)[2]
    return ((((x << n | rm1) << n | r0) << (n + 1) | rp1) << (n + 1)) | rdim


def edge_values(n):
    M = dyn_range(n)
    m = (1 << n) - 1
    xs = {0, 1, 2, M - 1, M - 2, M - 3}
    # every combination of extreme segment values that stays below M
    seg = [0, 1, m // 2, m - 1, m]
    for n2 in seg:
        for n1 in seg:
            for n0 in seg:
                xs.add((n2 << (2 * n)) + (n1 << n) + n0)
    # multiples of each modulus and their neighbours
    for mod in (m, m + 1, m + 2):
        for k in (1, 2, 3, M // mod - 1):
            for dlt in (-1, 0, 1):
                xs.add(k * mod + dlt)
    return sorted(x for x in xs if 0 <= x < M)


def main(ns):
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "vectors")
    os.makedirs(out, exist_ok=True)
    for n in ns:
        M = dyn_range(n)
        if n <= EXHAUSTIVE_MAX_N:
            xs, kind = range(M), "exhaustive"
        else:
            rng = random.Random(SEED + n)
            xs = edge_values(n) + [rng.randrange(M) for _ in range(N_RANDOM)]
            kind = "edge+random"
        digits = (7 * n + 2 + 3) // 4
        cnt = 0
        with open(os.path.join(out, f"base_n{n}.hex"), "w", newline="\n") as f:
            for x in xs:
                f.write(f"{pack(x, n):0{digits}x}\n")
                cnt += 1
        with open(os.path.join(out, f"base_n{n}.count"), "w", newline="\n") as f:
            f.write(f"{cnt}\n")
        print(f"n={n:2d} {kind:11s} vectors={cnt:,}")


if __name__ == "__main__":
    main([int(a) for a in sys.argv[1:]] or list(range(4, 11)))
