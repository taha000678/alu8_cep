#!/usr/bin/env python3
"""Fill the three CEP tables from LibreLane's final/metrics.json files.
Metrics that a run did not produce are printed as n/a, never guessed."""
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "librelane" / "runs"
arch = sys.argv[1] if len(sys.argv) > 1 else "rca"

def load(tag):
    p = ROOT / tag / "final" / "metrics.json"
    return json.loads(p.read_text()) if p.exists() else {}

def get(m, key, scale=1.0, nd=3):
    v = m.get(key)
    return "n/a" if v is None else f"{float(v) * scale:.{nd}f}"

def dynamic(m):
    a, b = m.get("power__internal__total"), m.get("power__switching__total")
    return "n/a" if a is None or b is None else f"{(a + b) * 1e6:.2f}"

def crit(m, period):
    s = m.get("timing__setup_r2r__ws")
    return None if s is None or abs(float(s)) > 1e6 else period - float(s)

def buffers(m):
    keys = [k for k in m if k.startswith("design__instance__count__class:")
            and k.split(":")[1] in ("buffer", "timing_repair_buffer", "clock_buffer")]
    return str(int(sum(m[k] for k in keys))) if keys else "n/a"

def violations(m):
    ks = ("timing__setup_vio__count", "timing__hold_vio__count")
    return "n/a" if any(k not in m for k in ks) else "setup %d, hold %d" % tuple(m[k] for k in ks)

def table(title, heads, rows):
    print(f"\n### {title}\n\n| Metric | " + " | ".join(heads) + " |")
    print("|---|" + "---|" * len(heads))
    for name, vals in rows:
        print(f"| {name} | " + " | ".join(vals) + " |")

A = [load("rca_20ns_u50"), load("cla_20ns_u50")]
cp = [crit(m, 20) for m in A]
f = lambda x, nd=3: "n/a" if x is None else f"{x:.{nd}f}"
table("Experiment A: architecture (post-route, 20 ns, 50 %)", ["RCA", "CLA"], [
    ("Cell count, incl. tap and timing cells", [get(m, "design__instance__count__stdcell", nd=0) for m in A]),
    ("Standard cell area (um2)", [get(m, "design__instance__area__stdcell", nd=1) for m in A]),
    ("Critical reg-to-reg path (ns)", [f(c) for c in cp]),
    ("Dynamic power (uW)", [dynamic(m) for m in A]),
    ("Leakage power (uW)", [get(m, "power__leakage__total", 1e6, 5) for m in A]),
    ("Total power (uW)", [get(m, "power__total", 1e6, 2) for m in A]),
    ("Estimated max frequency (MHz)", [f(1000 / c if c else None, 1) for c in cp]),
])
B = [load(f"{arch}_{p}ns_u50") for p in (10, 20, 40)]
table(f"Experiment B: clock period ({arch.upper()}, 50 %)", ["10 ns", "20 ns", "40 ns"], [
    ("Target frequency (MHz)", ["100", "50", "25"]),
    ("Setup slack (ns)", [get(m, "timing__setup__ws") for m in B]),
    ("Hold slack (ns)", [get(m, "timing__hold__ws") for m in B]),
    ("Standard cell area (um2)", [get(m, "design__instance__area__stdcell", nd=1) for m in B]),
    ("Buffer count", [buffers(m) for m in B]),
    ("Power (uW)", [get(m, "power__total", 1e6, 2) for m in B]),
    ("Timing violations", [violations(m) for m in B]),
])
C = [load(f"{arch}_20ns_u{u}") for u in (40, 50, 60)]
table(f"Experiment C: core utilization ({arch.upper()}, 20 ns)", ["40 %", "50 %", "60 %"], [
    ("Core area (um2)", [get(m, "design__core__area", nd=1) for m in C]),
    ("Wire length (um)", [get(m, "route__wirelength", nd=0) for m in C]),
    ("Routing congestion", ["see global routing log"] * 3),
    ("Clock skew, worst setup (ns)", [get(m, "clock__skew__worst_setup") for m in C]),
    ("Setup slack (ns)", [get(m, "timing__setup__ws") for m in C]),
    ("Hold slack (ns)", [get(m, "timing__hold__ws") for m in C]),
    ("DRC violations", ["not run"] * 3),
    ("Power (uW)", [get(m, "power__total", 1e6, 2) for m in C]),
])
print("""
Slacks are the worst over all PVT corners. Critical path = clock period minus the
worst register-to-register setup slack, so it includes setup time and clock
uncertainty. Power is OpenSTA's estimate at LibreLane's default corner with default
switching activity, not simulated activity. Signoff DRC, LVS and antenna checks were
skipped in these runs.""")
