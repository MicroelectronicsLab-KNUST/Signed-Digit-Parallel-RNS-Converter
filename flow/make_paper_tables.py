"""Write the LaTeX result tables of the paper from results/*.csv.

Usage (from the repository root):
    python flow/make_paper_tables.py <output_dir>
Writes <output_dir>/tab_forward.tex and <output_dir>/tab_reverse.tex (IEEEtran,
booktabs). Every number in those tables comes from these CSV files:
    forward: results/metrics.csv (this work, compare-and-select),
             results/baseline_signed_metrics.csv (signed carry-save extension of [Krstic]),
             results/baseline_metrics.csv (Krstic et al., unsigned)
    reverse: results/reverse_signed_metrics.csv (signed 8-case digit-parallel),
             results/reverse_unsigned_metrics.csv (Gallaher et al. + Mohan, unsigned),
             results/reverse_piestrak_metrics.csv (Piestrak, unsigned)
"""
import csv
import os
import sys


def load(path):
    return {int(r["N"]): r for r in csv.DictReader(open(path))}


def table(caption, label, cols, sets, note):
    # cols: list of (header, csv key, format); sets: list of (short name, rows)
    k = len(sets)
    lines = [r"\begin{table*}[!t]", r"\centering", rf"\caption{{{caption}}}", rf"\label{{{label}}}",
             r"\setlength{\tabcolsep}{4pt}",
             r"\begin{tabular}{@{}c" + ("|" + "r" * k) * len(cols) + "@{}}", r"\toprule"]
    head1 = " & ".join([""] + [rf"\multicolumn{{{k}}}{{c}}{{{h}}}" for h, _, _ in cols]) + r" \\"
    head2 = " & ".join([r"$N$"] + [s for _ in cols for s, _ in sets]) + r" \\ \midrule"
    lines += [head1, head2]
    for n in range(4, 11):
        cells = [str(n)]
        for _, key, fmt in cols:
            cells += [fmt.format(float(rows[n][key])) for _, rows in sets]
        lines.append(" & ".join(cells) + r" \\")
    lines += [r"\bottomrule", r"\end{tabular}", "", r"\vspace{2pt}",
              rf"\parbox{{\textwidth}}{{\footnotesize {note}}}", r"\end{table*}", ""]
    return "\n".join(lines)


COLS = [(r"Die area ($\mu m^2$)", "die_area_um2", "{:.0f}"),
        ("Cells", "cells", "{:.0f}"),
        ("Delay tt (ns)", "delay_nom_tt_ns", "{:.2f}"),
        ("Delay ss (ns)", "delay_worst_ns", "{:.2f}"),
        ("Power (mW)", "power_max_mW", "{:.3f}")]

out = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(out, exist_ok=True)
fwd = [("A", load("results/metrics.csv")),
       ("B", load("results/baseline_signed_metrics.csv")),
       ("K", load("results/baseline_metrics.csv"))]
rev = [("S", load("results/reverse_signed_metrics.csv")),
       ("G", load("results/reverse_unsigned_metrics.csv")),
       ("P", load("results/reverse_piestrak_metrics.csv"))]
open(os.path.join(out, "tab_forward.tex"), "w", newline="\n").write(table(
    r"Forward converters, Sky130, OpenLane~2 (same flow and constraints)", "tab:fwd", COLS, fwd,
    r"A: signed, compare-and-select (Section~V-A). B: signed, carry-save (Section~V-B). "
    r"K: unsigned encoder of Krsti\'c et al.\ \cite{b36}, inputs $[0,M-1]$. "
    r"Delay: input-to-output critical path at tt (25\,$^\circ$C, 1.80\,V) and ss (100\,$^\circ$C, 1.60\,V). "
    r"Power: vectorless estimate at the ff corner. All runs: 0 DRC and 0 LVS errors."))
open(os.path.join(out, "tab_reverse.tex"), "w", newline="\n").write(table(
    r"Reverse converters, Sky130, OpenLane~2 (same flow and constraints)", "tab:rev", COLS, rev,
    r"S: signed, digit-parallel with 8 cases (Section~VI). G: unsigned digit-parallel of Gallaher et al.\ \cite{b37} "
    r"with the correction of \cite{b38}, outputs $[0,M-1]$. P: unsigned converter of Piestrak \cite{b16} "
    r"(high-speed version). Conditions as in Table~\ref{tab:fwd}."))
print("wrote", out)
