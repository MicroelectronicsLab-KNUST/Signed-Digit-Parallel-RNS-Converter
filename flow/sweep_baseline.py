"""Run the OpenLane 2 flow for the Krstic et al. (2016) baseline, N = 4..10.

Same settings as config.json (the signed converter); only the design changes.
Usage (from this folder):
    python sweep_baseline.py                  # baseline_krstic, all N in 4..10
    python sweep_baseline.py --d1 4 8         # baseline_krstic_d1 (d port exposed)
    python sweep_baseline.py --signed         # baseline_krstic_signed (signed variant)
    python sweep_baseline.py --rev-signed     # reverse_signed (rtl/reverse_gallaher.sv)
    python sweep_baseline.py --rev-unsigned   # reverse_gallaher_unsigned
    python sweep_baseline.py --rev-piestrak   # reverse_piestrak (rtl/reverse_piestrak.sv)
    python sweep_baseline.py --rev-piestrak-signed  # reverse_piestrak_signed (+ sign correction)
Other non-numeric args are passed to openlane (e.g. --pdk-root ...).
Results land in runs/BASE_N_<N>/ (or BASED1_, SBASE_, REVS_, REVU_, REVP_, REVPS_ prefixes). Each run is pruned to
final/, the post-PnR STA step, logs and resolved.json to save disk space.
"""
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
VARIANTS = {  # flag: (DESIGN_NAME, RTL file, run-tag prefix)
    "--d1": ("baseline_krstic_d1", "baseline_krstic.sv", "BASED1_N_"),
    "--signed": ("baseline_krstic_signed", "baseline_krstic.sv", "SBASE_N_"),
    "--rev-signed": ("reverse_signed", "reverse_gallaher.sv", "REVS_N_"),
    "--rev-unsigned": ("reverse_gallaher_unsigned", "reverse_gallaher.sv", "REVU_N_"),
    "--rev-piestrak": ("reverse_piestrak", "reverse_piestrak.sv", "REVP_N_"),
    "--rev-piestrak-signed": ("reverse_piestrak_signed", "reverse_piestrak.sv", "REVPS_N_"),
}
chosen = [a for a in args if a in VARIANTS]
ns = [int(a) for a in args if a.isdigit()] or list(range(4, 11))
extra = [a for a in args if not a.isdigit() and a not in VARIANTS]

with open(os.path.join(HERE, "config_baseline.json")) as f:
    base = json.load(f)
prefix = "BASE_N_"
if chosen:
    top, rtl, prefix = VARIANTS[chosen[0]]
    base["DESIGN_NAME"] = top
    base["VERILOG_FILES"] = [f"dir::../rtl/{rtl}"]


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
