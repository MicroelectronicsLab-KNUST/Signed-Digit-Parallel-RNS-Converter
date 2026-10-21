"""Results figure of the paper (reverse converters versus n), from results/*.csv.

Usage (from the repository root):
    python flow/make_paper_plot.py <output.pdf>
Four panels (die area, delay tt, delay ss, power), one shared legend above.
Encoding:
  - hue = design: blue = this work (S), orange = Piestrak + sign correction (PS),
    aqua = Gallaher/Mohan (G), neutral gray = Piestrak unsigned (P, reference).
    Blue/orange/aqua is the validated default categorical order (slots 1-3; passes
    all-pairs CVD and normal-vision floors); P is drawn in muted ink, not a 4th hue.
  - line style = output: solid = signed, dashed = unsigned (secondary channel,
    survives grayscale print and colour-vision deficiency).
  - marker shape is unique per design (third channel).
Every y-axis starts at zero so the ratios discussed in the text read honestly.
"""
import csv
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.lines import Line2D  # noqa: E402

out = sys.argv[1] if len(sys.argv) > 1 else "fig_results.pdf"


def load(path):
    rows = {int(r["N"]): r for r in csv.DictReader(open(path))}
    return [rows[n] for n in sorted(rows)]


SERIES = [  # key, csv, label, colour, linestyle, marker, filled
    ("S", "results/reverse_signed_metrics.csv", "S: signed, this work", "#2a78d6", "-", "o", True),
    ("PS", "results/reverse_piestrak_signed_metrics.csv", "PS: Piestrak + sign correction", "#eb6834", "-", "s", True),
    ("G", "results/reverse_unsigned_metrics.csv", "G: Gallaher/Mohan (unsigned)", "#1baf7a", "--", "^", False),
    ("P", "results/reverse_piestrak_metrics.csv", "P: Piestrak (unsigned)", "#898781", "--", "D", False),
]
PANELS = [  # csv key, title, scale, ylim top, y ticks
    ("die_area_um2", r"Die area ($10^3\,\mu$m$^2$)", 1e-3, 18, [0, 5, 10, 15]),
    ("delay_nom_tt_ns", "Delay, tt corner (ns)", 1, 6.5, [0, 2, 4, 6]),
    ("delay_worst_ns", "Delay, ss corner (ns)", 1, 14.2, [0, 4, 8, 12]),
    ("power_max_mW", "Power, ff corner (mW)", 1, 0.45, [0, 0.1, 0.2, 0.3, 0.4]),
]
INK, INK2, MUTED, GRID, AXIS = "#0b0b0b", "#52514e", "#898781", "#e1e0d9", "#c3c2b7"
BUDGET = 11.75  # ns, 20 ns virtual clock minus 2 x 4 ns I/O delay and 0.25 ns uncertainty

plt.rcParams.update({
    "font.family": "serif", "font.serif": ["STIXGeneral", "Times New Roman", "DejaVu Serif"],
    "mathtext.fontset": "stix", "font.size": 8, "axes.titlesize": 8.5, "axes.labelsize": 8,
    "xtick.labelsize": 7.5, "ytick.labelsize": 7.5, "legend.fontsize": 7.8,
    "pdf.fonttype": 42, "axes.linewidth": 0.6,
})

data = {k: load(p) for k, p, *_ in SERIES}
fig, axes = plt.subplots(1, 4, figsize=(7.16, 1.95))
fig.subplots_adjust(left=0.045, right=0.995, bottom=0.17, top=0.78, wspace=0.32)

for ax, (key, title, scale, ytop, yt) in zip(axes, PANELS):
    for k, _, label, col, ls, mk, filled in SERIES:
        xs = [int(r["N"]) for r in data[k]]
        ys = [float(r[key]) * scale for r in data[k]]
        ax.plot(xs, ys, color=col, ls=ls, lw=1.6 if ls == "-" else 1.3, marker=mk,
                ms=4.2 if mk != "D" else 3.6, mfc=col if filled else "white", mec=col, mew=1.1,
                zorder=3 if k == "S" else 2, solid_capstyle="round", dash_capstyle="round",
                dashes=(4, 2) if ls == "--" else (None, None))
    ax.set_title(title, loc="left", color=INK, pad=4)
    ax.set_xlim(3.6, 10.4)
    ax.set_xticks(range(4, 11))
    ax.set_ylim(0, ytop)
    ax.set_yticks(yt)
    ax.set_xlabel(r"$n$", color=INK2, labelpad=1)
    ax.grid(axis="y", color=GRID, lw=0.6)
    ax.set_axisbelow(True)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    for s in ("left", "bottom"):
        ax.spines[s].set_color(AXIS)
    ax.tick_params(colors=INK2, length=2.5, width=0.6, pad=2)

# timing budget in the ss panel, and the one violation
ax = axes[2]
ax.axhline(BUDGET, color=INK2, lw=0.8, ls=(0, (1, 1.5)), zorder=1)
ax.text(3.75, BUDGET + 0.3, "budget 11.75 ns", color=INK2, fontsize=6.8, va="bottom", ha="left")
ps9 = next(r for r in data["PS"] if int(r["N"]) == 9)
ax.annotate(r"PS over, $n=9$", xy=(9, float(ps9["delay_worst_ns"])), xytext=(10.35, 13.0),
            fontsize=6.8, color=INK2, ha="right", va="center",
            arrowprops=dict(arrowstyle="-", color=INK2, lw=0.6, shrinkA=2, shrinkB=3.5))

handles = [Line2D([], [], color=c, ls=ls, lw=1.6 if ls == "-" else 1.3, marker=m,
                  ms=4.2 if m != "D" else 3.6, mfc=c if f else "white", mec=c, mew=1.1,
                  dashes=(4, 2) if ls == "--" else (None, None))
           for _, _, _, c, ls, m, f in SERIES]
fig.legend(handles, [s[2] for s in SERIES], loc="upper center", ncol=4, frameon=False,
           bbox_to_anchor=(0.52, 1.0), handlelength=2.6, columnspacing=1.6, handletextpad=0.5)
fig.savefig(out)
fig.savefig(out.rsplit(".", 1)[0] + ".png", dpi=300)
print("wrote", out)
