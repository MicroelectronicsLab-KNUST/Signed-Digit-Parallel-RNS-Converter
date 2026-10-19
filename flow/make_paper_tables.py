"""Write the LaTeX result tables of the paper from results/*.csv.

Usage (from the repository root):
    python flow/make_paper_tables.py <output_dir>          # draft v4 tables
    python flow/make_paper_tables.py <output_dir> --v5     # draft v5 tables
v4 writes <output_dir>/tab_forward.tex and tab_reverse.tex. v5 writes tab_rev5.tex
(four reverse converters) and tab_fwd5.tex (forward converters, appendix); in v5,
worst-corner delays with negative setup slack are marked with a dagger.
Every number in those tables comes from these CSV files:
    forward: results/metrics.csv (this work, compare-and-select),
             results/baseline_signed_metrics.csv (signed carry-save extension of [Krstic]),
             results/baseline_metrics.csv (Krstic et al., unsigned)
    reverse: results/reverse_signed_metrics.csv (signed 8-case digit-parallel),
             results/reverse_piestrak_signed_metrics.csv (Piestrak + sign correction),
             results/reverse_unsigned_metrics.csv (Gallaher et al. + Mohan, unsigned),
             results/reverse_piestrak_metrics.csv (Piestrak, unsigned)
"""
import csv
import os
import sys


def load(path):
    return {int(r["N"]): r for r in csv.DictReader(open(path))}


def table(caption, label, cols, sets, note, mark=None, colsep="4pt", size=None, booktabs=False):
    # cols: list of (header, csv key, format); sets: list of (short name, rows)
    # booktabs=True (v5): no vertical rules; groups separated by space and cmidrules
    k = len(sets)
    lines = [r"\begin{table*}[!t]", r"\centering", rf"\caption{{{caption}}}", rf"\label{{{label}}}",
             rf"\setlength{{\tabcolsep}}{{{colsep}}}"]
    if size:
        lines.append(size)
    sep = r"@{\hspace{9pt}}" if booktabs else "|"
    lines += [r"\begin{tabular}{@{}c" + "".join(sep + "r" * k for _ in cols) + "@{}}", r"\toprule"]
    head1 = " & ".join([""] + [rf"\multicolumn{{{k}}}{{c}}{{{h}}}" for h, _, _ in cols]) + r" \\"
    if booktabs:
        head1 += " " + " ".join(rf"\cmidrule(lr){{{2 + i * k}-{1 + (i + 1) * k}}}" for i in range(len(cols)))
    head2 = " & ".join([r"$N$"] + [s for _ in cols for s, _ in sets]) + r" \\ \midrule"
    lines += [head1, head2]
    for n in range(4, 11):
        cells = [str(n)]
        for _, key, fmt in cols:
            for _, rows in sets:
                v = fmt.format(float(rows[n][key]))
                if mark and mark(key, rows[n]):
                    v += r"$^\dagger$"
                cells.append(v)
        lines.append(" & ".join(cells) + r" \\")
    lines += [r"\bottomrule", r"\end{tabular}", "", r"\vspace{2pt}",
              rf"\parbox{{\textwidth}}{{\footnotesize {note}}}", r"\end{table*}", ""]
    return "\n".join(lines)


def neg_slack(key, row):
    return key == "delay_worst_ns" and float(row["setup_ws_worst_ns"]) < 0


COLS = [(r"Die area ($\mu m^2$)", "die_area_um2", "{:.0f}"),
        ("Cells", "cells", "{:.0f}"),
        ("Delay tt (ns)", "delay_nom_tt_ns", "{:.2f}"),
        ("Delay ss (ns)", "delay_worst_ns", "{:.2f}"),
        ("Power (mW)", "power_max_mW", "{:.3f}")]
COLS5 = [(r"Die area ($\mu m^2$)", "die_area_um2", "{:.0f}"),
         ("Delay tt (ns)", "delay_nom_tt_ns", "{:.2f}"),
         ("Delay ss (ns)", "delay_worst_ns", "{:.2f}"),
         ("Power (mW)", "power_max_mW", "{:.3f}")]

out = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "."
os.makedirs(out, exist_ok=True)
fwd = [("A", load("results/metrics.csv")),
       ("B", load("results/baseline_signed_metrics.csv")),
       ("K", load("results/baseline_metrics.csv"))]

if "--v5" in sys.argv:
    rev5 = [("S", load("results/reverse_signed_metrics.csv")),
            ("PS", load("results/reverse_piestrak_signed_metrics.csv")),
            ("G", load("results/reverse_unsigned_metrics.csv")),
            ("P", load("results/reverse_piestrak_metrics.csv"))]
    open(os.path.join(out, "tab_rev5.tex"), "w", newline="\n").write(table(
        r"Reverse converters in Sky130 (OpenLane~2, identical flow and constraints)", "tab:rev", COLS5, rev5,
        r"Signed outputs in $[-M/2, M/2-1]$: S, this work (Section~V); PS, Piestrak \cite{b16} followed by the "
        r"sign correction $X \ge M/2 \Rightarrow X - M$. Unsigned outputs in $[0, M-1]$: G, Gallaher et al.\ \cite{b37} "
        r"with the correction of \cite{b38}; P, Piestrak \cite{b16} (high-speed version). "
        r"Delay: input-to-output critical path at tt (25\,$^\circ$C, 1.80\,V) and ss (100\,$^\circ$C, 1.60\,V). "
        r"Power: vectorless estimate at the ff corner. $^\dagger$Longer than the 11.75\,ns path budget of the 20\,ns "
        r"constraint (negative setup slack). All runs: 0 DRC and 0 LVS errors.",
        mark=neg_slack, colsep="3.2pt", size=r"\footnotesize", booktabs=True))
    open(os.path.join(out, "tab_fwd5.tex"), "w", newline="\n").write(table(
        r"Forward converters in Sky130 (same flow and constraints as Table~\ref{tab:rev})", "tab:fwd", COLS, fwd,
        r"A: signed, compare-and-select (Fig.~\ref{fig:fwd}a). B: signed, carry-save (Fig.~\ref{fig:fwd}b). "
        r"K: unsigned encoder of Krsti\'c et al.\ \cite{b36}, inputs $[0,M-1]$. Conditions as in Table~\ref{tab:rev}.",
        mark=neg_slack, colsep="3.2pt", size=r"\footnotesize", booktabs=True))
    print("wrote v5 tables to", out)
    sys.exit(0)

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
