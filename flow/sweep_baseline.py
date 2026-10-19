"""Run the OpenLane 2 flow for the Krstic et al. (2016) baseline, N = 4..10.

Same settings as config.json (the signed converter); only the design changes.
Usage (from this folder):
    python sweep_baseline.py                  # baseline_krstic, all N in 4..10
    python sweep_baseline.py --d1 4 8         # baseline_krstic_d1 (d port exposed)
    python sweep_baseline.py --signed         # baseline_krstic_signed (signed variant)
Other non-numeric args are passed to openlane (e.g. --pdk-root ...).
Results land in runs/BASE_N_<N>/ (or runs/BASED1_N_<N>/, runs/SBASE_N_<N>/). Each run is pruned to
final/, the post-PnR STA step, logs and resolved.json to save disk space.
"""
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
d1 = "--d1" in args
signed = "--signed" in args
ns = [int(a) for a in args if a.isdigit()] or list(range(4, 11))
extra = [a for a in args if not a.isdigit() and a not in ("--d1", "--signed")]
prefix = "BASED1_N_" if d1 else "SBASE_N_" if signed else "BASE_N_"

with open(os.path.join(HERE, "config_baseline.json")) as f:
    base = json.load(f)
if d1:
    base["DESIGN_NAME"] = "baseline_krstic_d1"
elif signed:
    base["DESIGN_NAME"] = "baseline_krstic_signed"


def prune(run):
    for e in os.listdir(run):
        p = os.path.join(run, e)
        if os.path.isdir(p) and e != "final" and "stapostpnr" not in e:
            shutil.rmtree(p)


failed = []
for n in ns:
    print(f"\n--- Starting baseline run ({base['DESIGN_NAME']}) for N = {n} ---")
    config = dict(base, SYNTH_PARAMETERS=[f"N={n}"])
    temp_config = os.path.join(HERE, f"config_N{n}.json")
    with open(temp_config, "w") as f:
        json.dump(config, f, indent=4)
    tag = f"{prefix}{n}"
    try:
        subprocess.run(["openlane", *extra, temp_config, "--run-tag", tag, "--overwrite"],
                       check=True, cwd=HERE)
    except subprocess.CalledProcessError as e:
        print(f"Error during run N={n}: {e}")
        failed.append(n)
    finally:
        os.remove(temp_config)
        if os.path.isdir(os.path.join(HERE, "runs", tag)):
            prune(os.path.join(HERE, "runs", tag))

sys.exit(1 if failed else 0)
