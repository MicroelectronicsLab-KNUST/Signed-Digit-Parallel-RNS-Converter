"""Results figure of the paper (reverse converters versus n), from results/*.csv.

Usage (from the repository root):
    python flow/make_paper_plot.py <output.pdf> [<preview.png>]
The optional PNG is a 300 dpi preview (e.g. paper/figs_5_png/fig_results.png).
2 x 2 small multiples (die area, delay tt, delay ss, power), sized for one IEEE
column, one shared legend above. Plain lines, no markers:
  - hue = design: blue = this work (S), orange = Piestrak + sign correction (PS),
    aqua = Gallaher/Mohan (G), neutral gray = Piestrak unsigned (P, reference).
    Blue/orange/aqua is the validated default categorical order (slots 1-3; passes
    all-pairs CVD and normal-vision floors); P is muted ink, not a 4th hue.
  - line style = output: solid = signed, dashed = unsigned (survives grayscale).
  - the gap between the two signed designs (S and PS) is shaded lightly: it is the
    saving the paper discusses.
  - S and PS carry direct end labels (text only); the legend carries all four.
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


SERIES = [  # key, csv, legend label, colour, dashed, line width
    ("S", "results/reverse_signed_metrics.csv", "S: signed, this work", "#2a78d6", False, 1.2),
    ("PS", "results/reverse_piestrak_signed_metrics.csv", "PS: Piestrak + sign corr.", "#eb6834", False, 1.2),
    ("G", "results/reverse_unsigned_metrics.csv", "G: Gallaher/Mohan, unsigned", "#1baf7a", True, 0.9),
    ("P", "results/reverse_piestrak_metrics.csv", "P: Piestrak, unsigned", "#9a9892", True, 0.9),
]
PANELS = [  # csv key, title, scale, ylim top, y ticks
    ("die_area_um2", r"Die area ($10^3\,\mu$m$^2$)", 1e-3, 17.5, [0, 5, 10, 15]),
    ("delay_nom_tt_ns", "Delay, tt corner (ns)", 1, 6.6, [0, 2, 4, 6]),
    ("delay_worst_ns", "Delay, ss corner (ns)", 1, 13.6, [0, 4, 8, 12]),
    ("power_max_mW", "Power, ff corner (mW)", 1, 0.43, [0, 0.1, 0.2, 0.3, 0.4]),
]
INK, INK2, GRID, AXIS = "#0b0b0b", "#52514e", "#e6e5df", "#c3c2b7"
BUDGET = 11.75  # ns: 20 ns virtual clock minus 2 x 4 ns I/O delay and 0.25 ns uncertainty

plt.rcParams.update({
    "font.family": "serif", "font.serif": ["STIXGeneral", "Times New Roman", "DejaVu Serif"],
    "mathtext.fontset": "stix", "font.size": 7.5, "axes.titlesize": 7.8,
    "xtick.labelsize": 6.8, "ytick.labelsize": 6.8, "legend.fontsize": 6.9,
    "pdf.fonttype": 42, "axes.linewidth": 0.6,
})

data = {k: load(p) for k, p, *_ in SERIES}
fig, axes = plt.subplots(2, 2, figsize=(3.5, 3.15))
fig.subplots_adjust(left=0.085, right=0.935, bottom=0.075, top=0.825, wspace=0.36, hspace=0.42)

for ax, (key, title, scale, ytop, yt) in zip(axes.flat, PANELS):
    xs = [int(r["N"]) for r in data["S"]]
    yv = {k: [float(r[key]) * scale for r in data[k]] for k, *_ in SERIES}
    # shaded saving between the two signed designs
    ax.fill_between(xs, yv["S"], yv["PS"], color="#eb6834", alpha=0.10, lw=0, zorder=1)
    for k, _, _, col, dashed, lw in reversed(SERIES):
        ax.plot(xs, yv[k], color=col, lw=lw, ls=(0, (3.2, 1.8)) if dashed else "-",
                solid_capstyle="round", dash_capstyle="round", solid_joinstyle="round", zorder=3)
    # direct end labels for the two signed designs
    for k in ("S", "PS"):
        col = next(s[3] for s in SERIES if s[0] == k)
        ax.text(xs[-1] + 0.15, yv[k][-1], k, color=INK, fontsize=6.6, va="center", ha="left")
    ax.set_title(title, loc="left", color=INK, pad=3)
    ax.set_xlim(3.8, 10)
    ax.set_xticks(range(4, 11))
    ax.set_ylim(0, ytop)
    ax.set_yticks(yt)
    ax.grid(axis="y", color=GRID, lw=0.55)
    ax.set_axisbelow(True)
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    ax.spines["bottom"].set_color(AXIS)
    ax.tick_params(axis="y", length=0, pad=2, colors=INK2)
    ax.tick_params(axis="x", length=2, width=0.6, pad=1.5, colors=INK2)
for ax in axes[1]:
    ax.set_xlabel(r"$n$", color=INK2, labelpad=0.5)

# timing budget in the ss panel (the PS violation at n = 9 is stated in the caption)
ax = axes[1, 0]
ax.axhline(BUDGET, color=INK2, lw=0.7, ls=(0, (1, 1.4)), zorder=2)
ax.text(4.05, BUDGET + 0.35, "budget 11.75 ns", color=INK2, fontsize=6.2, va="bottom", ha="left")

handles = [Line2D([], [], color=c, lw=lw, ls=(0, (3.2, 1.8)) if d else "-",
                  solid_capstyle="round", dash_capstyle="round") for _, _, _, c, d, lw in SERIES]
fig.legend(handles, [s[2] for s in SERIES], loc="upper center", ncol=2, frameon=False,
           bbox_to_anchor=(0.5, 1.0), handlelength=2.4, columnspacing=1.4, handletextpad=0.5,
           labelspacing=0.35)
fig.savefig(out)
if len(sys.argv) > 2:
    fig.savefig(sys.argv[2], dpi=300)
print("wrote", out)
