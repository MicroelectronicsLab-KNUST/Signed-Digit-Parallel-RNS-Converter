"""Write the pgfplots data files used by the paper's figures.

Usage (from the repository root):
    python flow/make_paper_figs.py <output_dir> [n_casemap]
Writes
  <out>/casemap_<case>.dat   (A, B) points of every signed input in [-M/2, M/2-1]
                             for n = n_casemap (default 4), one file per reverse
                             case (a, b); the case is recomputed from the forward
                             tables, independently of the RTL
  <out>/rev_<design>.dat     n, die area, tt delay, ss delay, power for the
                             reverse converters, from results/*.csv
  <out>/fwd_<design>.dat     the same for the forward converters
"""
import csv
import os
import sys

out = sys.argv[1] if len(sys.argv) > 1 else "."
nc = int(sys.argv[2]) if len(sys.argv) > 2 else 4
os.makedirs(out, exist_ok=True)

# ---- case map ------------------------------------------------------------
m1, m0, p1 = 2**nc - 1, 2**nc, 2**nc + 1
M = m1 * m0 * p1
pts = {}
for N in range(-(M // 2), M // 2):
    u = N & (2**(3 * nc) - 1)
    N0, N1, N2 = u & (m0 - 1), (u >> nc) & (m0 - 1), u >> (2 * nc)
    if N2 >> (nc - 1):
        N2 -= m0
    S, T = N2 + N1 + N0, N2 - N1 + N0
    a = -1 if S < 0 else 0 if S < m1 else 1 if S < 2 * m1 else 2
    b = 2 if T < -p1 else 1 if T < 0 else 0 if T < p1 else -1
    r_1, r0, r1 = S - a * m1, N0, T + b * p1
    assert (r_1, r0, r1) == (N % m1, N % m0, N % p1)
    pts.setdefault((a, b), set()).add((r_1 + r1 - 2 * r0, r_1 - r1))
names = {(1, 0): "p1z", (0, 1): "zp1", (0, 0): "zz", (1, 1): "p1p1", (-1, 1): "m1p1",
         (0, 2): "zp2", (1, -1): "p1m1", (2, 0): "p2z"}
assert set(pts) == set(names), sorted(pts)
for k, v in pts.items():
    with open(os.path.join(out, f"casemap_{names[k]}.dat"), "w", newline="\n") as f:
        f.write("A B\n")
        for A, B in sorted(v):
            f.write(f"{A} {B}\n")
print("case map n =", nc, {names[k]: len(v) for k, v in pts.items()})

# ---- results -------------------------------------------------------------
def dump(tag, path):
    rows = {int(r["N"]): r for r in csv.DictReader(open(path))}
    with open(os.path.join(out, f"{tag}.dat"), "w", newline="\n") as f:
        f.write("n area tt ss power\n")
        for n in sorted(rows):
            r = rows[n]
            f.write(f"{n} {r['die_area_um2']} {r['delay_nom_tt_ns']} {r['delay_worst_ns']} {r['power_max_mW']}\n")

for tag, path in [("rev_S", "results/reverse_signed_metrics.csv"),
                  ("rev_PS", "results/reverse_piestrak_signed_metrics.csv"),
                  ("rev_G", "results/reverse_unsigned_metrics.csv"),
                  ("rev_P", "results/reverse_piestrak_metrics.csv"),
                  ("fwd_A", "results/metrics.csv"),
                  ("fwd_B", "results/baseline_signed_metrics.csv"),
                  ("fwd_K", "results/baseline_metrics.csv")]:
    if os.path.isfile(path):
        dump(tag, path)
print("wrote", out)
