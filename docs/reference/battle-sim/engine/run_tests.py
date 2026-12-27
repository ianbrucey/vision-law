"""
Known-answer tests for the Battle-Sim core.

The expectations in this file were derived BY HAND from the case
records first (SnatchMasters claims-anatomy matrix, 2026-11-04;
battlefield-model.md §5 for Romine) — the engine is graded against
the hand analysis, never the other way round.

Run: python3 run_tests.py
"""

import copy
import json
import sys

from engine import (evaluate_argument, evaluate_case, evaluate_claim,
                    evaluate_motion, sensitivity)

PASS = []


def check(name, cond, detail=""):
    if not cond:
        print(f"FAIL  {name}  {detail}")
        sys.exit(1)
    PASS.append(name)
    print(f"pass  {name}")


def load(path):
    with open(path) as f:
        return json.load(f)


count1 = load("fixtures/count1.json")
count1_b = load("fixtures/count1_after_supplement.json")
romine = load("fixtures/romine.json")

# --- 1. Determinism: same inputs, same run, same hash, forever ------
r1 = evaluate_case(count1)
r2 = evaluate_case(count1)
check("determinism: identical repeat runs",
      json.dumps(r1, sort_keys=True) == json.dumps(r2, sort_keys=True))
check("determinism: inputs_hash present and stable",
      r1[0]["inputs_hash"] == r2[0]["inputs_hash"] and len(r1[0]["inputs_hash"]) == 16)

# --- 2. Count I on today's record: the hand analysis says GRAY, -----
# ---    with justification (I-3) as the center of gravity, because --
# ---    the claim stands only while the defense proves nothing. -----
c1 = r1[0]
check("count I: band is gray_zone", c1["band"] == "gray_zone", c1["band"])
check("count I: center of gravity is I-3 (justification)",
      c1["center_of_gravity"].startswith("The taking was unauthorized"))
check("count I: burden rule fired on I-3",
      any("unauthorized" in n for n in c1["burden_rule_applied"]))
check("count I: I-2 satisfied by proof at 1.00 (RFA admission)",
      next(e for e in c1["elements"] if e["id"] == "I-2")["value"] == 1.0)
check("count I: I-4 open (adversary's Johnson argument drags it under the bar)",
      next(e for e in c1["elements"] if e["id"] == "I-4")["outcome"] == "open")
check("count I: remedy separates proven from claimed",
      c1["remedy_result"]["documented_or_proven"] == 1948.47
      and c1["remedy_result"]["as_claimed"] == 15257.47)

# --- 3. Sensitivity: the top lever for Count I is the missing -------
# ---    justification evidence — i.e. the conferral letter's ask. ---
s1 = sensitivity(count1["claims"][0])
check("count I sensitivity: top lever is I-3",
      s1["levers"][0]["element"].startswith("The taking was unauthorized"),
      str([l["element"] for l in s1["levers"]]))
check("count I sensitivity: I-3 lever names the discovery gaps",
      any("Rog 22" in g for g in s1["levers"][0]["gap_refs"]))

# --- 4. Run B: their supplement lands; the taking strand collapses --
c1b = evaluate_case(count1_b)[0]
i3b = next(e for e in c1b["elements"] if e["id"] == "I-3")
check("count I after supplement: I-3 failed on proof", i3b["outcome"] == "failed")
check("count I after supplement: band drops to weak (only breach-of-peace limps)",
      c1b["band"] == "weak", c1b["band"])

# --- 5. Posture matters: at pleading, the unjudged element is -------
# ---    assumed, not burden-ruled. ----------------------------------
c1p = evaluate_case(count1, posture="pleading")[0]
i3p = next(e for e in c1p["elements"] if e["id"] == "I-3")
check("pleading posture: I-3 assumed, not burden-ruled",
      i3p["outcome"] == "satisfied" and "pleading" in i3p["how"])

# --- 6. A judge's ruling enters as a branch effect ------------------
c1r = evaluate_claim(count1["claims"][0], branch_effects={"I-3": "failed"})
i3r = next(e for e in c1r["elements"] if e["id"] == "I-3")
check("branch effect: I-3 decided by ruling", "ruling" in i3r["how"])

# --- 7. Romine: the model document's own expectations ---------------
rom = evaluate_case(romine)
claim1, claim2 = rom[0], rom[1]
check("romine claim 1: weak (offset unproved — burden rule)",
      claim1["band"] == "weak", claim1["band"])
s_r1 = sensitivity(romine["claims"][0])
check("romine claim 1 sensitivity: top lever is the offset element",
      s_r1["levers"][0]["element"].startswith("No lawful offset"))
check("romine claim 2: gray_zone", claim2["band"] == "gray_zone", claim2["band"])
check("romine claim 2: center of gravity is willfulness",
      "willful" in claim2["center_of_gravity"])
s_r2 = sensitivity(romine["claims"][1])
check("romine claim 2 sensitivity: top lever is willfulness (the breakage question)",
      "willful" in s_r2["levers"][0]["element"]
      and any("breakage" in g for g in s_r2["levers"][0]["gap_refs"]))
check("romine claim 2 remedy: $200 proven / $1,400 as claimed (illustrative penalty)",
      claim2["remedy_result"]["documented_or_proven"] == 200
      and claim2["remedy_result"]["as_claimed"] == 1400)

# --- 8. Gates evaluate before merits --------------------------------
fbpa = {"claims": [{
    "name": "Count IV — FBPA (as modeled from today's record)", "kind": "claim",
    "gates": [{"name": "Gate: 30-day pre-suit demand, O.C.G.A. 10-1-399(b)",
               "kind": "gate",
               "elements": [{"id": "G-1", "name": "Written demand sent 30+ days before suit",
                             "burden_holder": "proponent", "threshold": 0.50,
                             "assessments": []}]}],
    "elements": [{"id": "F-1", "name": "Unfair or deceptive act",
                  "burden_holder": "proponent", "threshold": 0.50,
                  "assessments": [{"assessor": "agent", "call": "satisfied",
                                   "credence": 0.80}]}]}]}
g_sj = evaluate_case(fbpa)[0]
check("gate: unproved pre-suit demand kills the claim at SJ posture",
      g_sj["band"] == "gate_failed", g_sj["band"])
g_pl = evaluate_case(fbpa, posture="pleading")[0]
check("gate: at pleading posture the same claim proceeds",
      g_pl["band"] != "gate_failed", g_pl["band"])

# --- 9. Motions: the movant carries the premises or loses -----------
def premise(pid, name, assessments):
    return {"id": pid, "name": name, "burden_holder": "proponent",
            "threshold": 0.50, "assessments": assessments}

sat = lambda c: [{"assessor": "agent", "call": "satisfied", "credence": c}]
msj_weak = {"name": "Defendant's MSJ (hypothetical)", "arguments": [
    {"name": "No genuine dispute + entitled to judgment", "necessity": "necessary_to_relief",
     "elements": [premise("P-1", "No genuine dispute of material fact", sat(0.55)),
                  premise("P-2", "Entitled to judgment as a matter of law", [])]}]}
check("motion: an unproved premise defeats the movant (denied)",
      evaluate_motion(msj_weak)["outcome"] == "denied")
msj_strong = copy.deepcopy(msj_weak)
msj_strong["arguments"][0]["elements"][0]["assessments"] = sat(0.90)
msj_strong["arguments"][0]["elements"][1]["assessments"] = sat(0.85)
check("motion: all premises carried convincingly -> granted",
      evaluate_motion(msj_strong)["outcome"] == "granted")
msj_bare = copy.deepcopy(msj_weak)
msj_bare["arguments"][0]["elements"][1]["assessments"] = sat(0.85)
check("motion: a premise barely over the bar (0.55) stays gray — the human's call",
      evaluate_motion(msj_bare)["outcome"] == "gray_zone")

print(f"\n{len(PASS)} checks passed.")
