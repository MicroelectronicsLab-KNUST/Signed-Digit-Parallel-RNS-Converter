"""Collect per-N metrics of the Krstic et al. (2016) baseline from
flow/runs/BASE_N_<N> (and BASED1_N_<N>, SBASE_N_<N>, if present) into
results/baseline_metrics.csv (and results/baseline_d1_metrics.csv,
results/baseline_signed_metrics.csv). Same definitions as extract_metrics.py:
delay = data arrival time of the worst path minus the 4 ns input delay. Run from
the repository root after flow/sweep_baseline.py."""
import csv
import json
import os
import re

RUNS = "flow/runs"
IO_DELAY = 4.0  # IO_DELAY_CONSTRAINT 20% of 20 ns (checked in resolved.json below)
SETS = {"BASE_N_": "results/baseline_metrics.csv", "BASED1_N_": "results/baseline_d1_metrics.csv",
        "SBASE_N_": "results/baseline_signed_metrics.csv",
        "REVS_N_": "results/reverse_signed_metrics.csv",
        "REVU_N_": "results/reverse_unsigned_metrics.csv",
        "REVP_N_": "results/reverse_piestrak_metrics.csv",
        "REVPS_N_": "results/reverse_piestrak_signed_metrics.csv"}


def arrival(rpt):
    return float(re.search(r"([0-9.]+)\s+data arrival time", open(rpt).read()).group(1))


def total_power_mw(rpt):
    m = re.search(r"^Total\s+\S+\s+\S+\s+\S+\s+(\S+)", open(rpt).read(), re.M)
    return float(m.group(1)) * 1e3


def row(R, n):
    cfg = json.load(open(f"{R}/resolved.json"))
    assert cfg["CLOCK_PERIOD"] == 20 and cfg["IO_DELAY_CONSTRAINT"] == 20, n
    m = json.load(open(f"{R}/final/metrics.json"))
    sta = f"{R}/" + [d for d in os.listdir(R) if "stapostpnr" in d][0]
    ws = {k.split(":")[1]: v for k, v in m.items() if k.startswith("timing__setup__ws__corner:")}
    pw = {c: total_power_mw(f"{sta}/{c}/power.rpt") for c in os.listdir(sta)
          if os.path.isfile(f"{sta}/{c}/power.rpt")}
    return dict(
        N=n,
        design=cfg["DESIGN_NAME"],
        die_area_um2=m["design__die__area"],
        cell_area_um2=round(m["design__instance__area"], 2),
        cells=m["design__instance__count"],
        setup_ws_worst_ns=round(m["timing__setup__ws"], 2),
        ws_worst_corner=min(ws, key=ws.get),
        delay_nom_tt_ns=round(arrival(f"{sta}/nom_tt_025C_1v80/max.rpt") - IO_DELAY, 2),
        delay_worst_ns=round(arrival(f"{sta}/{min(ws, key=ws.get)}/max.rpt") - IO_DELAY, 2),
        power_max_mW=round(m["power__total"] * 1e3, 3),
        power_max_corner=max(pw, key=pw.get),
        power_nom_tt_mW=round(pw["nom_tt_025C_1v80"], 3),
        drc_errors=m.get("route__drc_errors"),
        lvs_errors=m.get("design__lvs_error__count"),
    )


for prefix, out in SETS.items():
    rows = []
    for n in range(4, 11):
        R = f"{RUNS}/{prefix}{n}"
        if os.path.isfile(f"{R}/final/metrics.json"):
            rows.append(row(R, n))
            print(rows[-1])
    if rows:
        with open(out, "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]))
            w.writeheader()
            w.writerows(rows)
        print(f"wrote {out} ({len(rows)} rows)")
