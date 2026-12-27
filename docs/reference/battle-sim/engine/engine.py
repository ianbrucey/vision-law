"""
Battle-Sim core — Layer 2: the deterministic computation.

Reference implementation v0.1 (2026-11-04). Framework-free, stdlib-only,
deliberately small: this is the verdict form, not the jury.

WHAT THIS CODE NEVER DOES
  It never reads a document, a sentence, or a legal text. Every semantic
  judgment — does this fact support this element, how strongly, is this
  conduct within the standard — arrives as a RECORDED ASSESSMENT made by
  Layer 1 (an agent or a human), shaped like the `assessments` table in
  the schema. This code only combines recorded judgments:

    gates first -> AND (claims) / necessity-OR (motions) ->
    the burden rule for what was never proved -> thresholds ->
    remedy arithmetic -> sensitivity (what would move the outcome).

  Same inputs -> same output, forever. Inputs are hashed into every
  result so any run can be reproduced and audited (the schema's
  `characterizations` row, computed).

TERMS
  burden_holder is COMPONENT-relative: 'proponent' = the side that
  needs this component to succeed (claimant for a claim, movant for an
  argument), 'opponent' = the side resisting it. Elements sharing an
  or_group are ALTERNATIVES: the group lives if any member lives
  (e.g. a taking is wrongful if unauthorized OR in breach of the peace).

CONVENTIONS (modeling choices, recorded as such — Ian ratifies or changes)
  C1. The operative assessment for an element is the strongest-authority
      non-adversary judgment (human > agent); an adversary assessment
      that DISAGREES lowers the effective credence by half the
      adversary's credence. Agreement changes nothing.
  C2. An element is SATISFIED when the prevailing call is 'satisfied'
      with effective credence above its threshold; FAILED when the
      prevailing call is 'not_satisfied' above its threshold; otherwise
      OPEN (judged, but neither side cleared the bar).
  C3. An element with NO assessment is UNJUDGED. At pleading posture it
      is assumed (allegations rule) and flagged. At summary_judgment /
      trial posture the burden rule is LIVE: unjudged resolves against
      its burden holder.
  C4. A by-default satisfaction is worth exactly the threshold — it
      counts, but it is never strong, and it marks the run.
  C5. Bands, from group outcomes: a group failed by JUDGMENT ->
      not_viable; failed by BURDEN RULE only -> weak (curable — a
      discovery target, priced by sensitivity); a surviving group worth
      < 0.40 -> weak; any group open or satisfied by default ->
      gray_zone; else by score: > 0.80 strong, > 0.65 viable,
      >= 0.40 gray_zone, else weak. Gray routes to the human.
"""

import hashlib
import json


# ---------------------------------------------------------------------
# Layer 1 output -> one effective judgment per element
# ---------------------------------------------------------------------

def effective_judgment(assessments):
    """Collapse an element's recorded assessments into one effective
    (call, credence, detail) per convention C1. None if unjudged."""
    if not assessments:
        return None
    rank = {"human": 3, "agent": 2, "code": 1}
    primary_pool = [a for a in assessments if a.get("assessor") != "adversary_agent"]
    if not primary_pool:
        primary_pool = assessments
    primary = max(primary_pool, key=lambda a: (rank.get(a.get("assessor", "agent"), 2),
                                               a.get("credence", 0)))
    call, cred = primary["call"], float(primary["credence"])
    detail = f"primary: {primary.get('assessor','agent')} {call} @ {cred:.2f}"
    for adv in assessments:
        if adv.get("assessor") == "adversary_agent" and adv["call"] != call:
            cred = max(0.0, cred - 0.5 * float(adv["credence"]))
            detail += (f"; adversary disagrees ({adv['call']} @ "
                       f"{float(adv['credence']):.2f}) -> effective {cred:.2f}")
    return {"call": call, "credence": cred, "detail": detail}


# ---------------------------------------------------------------------
# Element evaluation
# ---------------------------------------------------------------------

def evaluate_element(el, posture="summary_judgment", branch_effect=None):
    """One predicate -> outcome in {satisfied, failed, open} + value."""
    base = {"id": el["id"], "name": el["name"], "burden_holder": el["burden_holder"],
            "threshold": el.get("threshold", 0.50)}
    if branch_effect is not None:
        # A judge ruled: the branch's stated effect IS the outcome.
        outcome = {"satisfied": "satisfied", "failed": "failed", "moot": "open"}[branch_effect]
        return {**base, "outcome": outcome,
                "value": el.get("threshold", 0.50) if outcome == "satisfied" else 0.0,
                "how": f"decided by ruling (branch effect: {branch_effect})",
                "by_default": False}
    j = effective_judgment(el.get("assessments", []))
    if j is None:
        if posture == "pleading":
            return {**base, "outcome": "satisfied", "value": el.get("threshold", 0.50),
                    "how": "UNJUDGED — assumed at pleading posture (allegations rule)",
                    "by_default": True}
        if el["burden_holder"] == "opponent":
            return {**base, "outcome": "satisfied", "value": el.get("threshold", 0.50),
                    "how": "UNJUDGED — burden rule: opponent bore the burden and proved nothing",
                    "by_default": True}
        return {**base, "outcome": "failed", "value": 0.0,
                "how": "UNJUDGED — burden rule: proponent bore the burden and proved nothing",
                "by_default": True}
    if j["call"] == "satisfied" and j["credence"] > base["threshold"]:
        return {**base, "outcome": "satisfied", "value": j["credence"],
                "how": f"by proof ({j['detail']})", "by_default": False}
    if j["call"] == "not_satisfied" and j["credence"] > base["threshold"]:
        return {**base, "outcome": "failed", "value": 0.0,
                "how": f"judged not satisfied ({j['detail']})", "by_default": False}
    return {**base, "outcome": "open", "value": j["credence"],
            "how": f"judged but under the bar ({j['detail']})", "by_default": False}


# ---------------------------------------------------------------------
# Combination — group-aware. A group is an element or an or_group of
# alternatives; the component is the AND of its groups.
# ---------------------------------------------------------------------

def _combine(elements, results):
    groups = {}
    for el, r in zip(elements, results):
        groups.setdefault(el.get("or_group") or el["id"], []).append(r)
    summaries = []
    for gname, rs in groups.items():
        satisfied = [r for r in rs if r["outcome"] == "satisfied"]
        opened = [r for r in rs if r["outcome"] == "open"]
        if satisfied:
            rep = max(satisfied, key=lambda r: r["value"])
            summaries.append({"group": gname, "outcome": "satisfied",
                              "value": rep["value"], "rep": rep,
                              "by_default": rep["by_default"]})
        elif opened:
            rep = max(opened, key=lambda r: r["value"])
            summaries.append({"group": gname, "outcome": "open",
                              "value": rep["value"], "rep": rep, "by_default": False})
        else:
            rep = rs[0]
            summaries.append({"group": gname, "outcome": "failed", "value": 0.0,
                              "rep": rep,
                              "by_default": all(r["by_default"] for r in rs)})
    score = min((s["value"] for s in summaries), default=0.0)
    if any(s["outcome"] == "failed" and not s["by_default"] for s in summaries):
        band = "not_viable"
    elif any(s["outcome"] == "failed" for s in summaries):
        band = "weak"
    elif any(s["value"] < 0.40 for s in summaries):
        band = "weak"
    elif any(s["outcome"] == "open" or s["by_default"] for s in summaries):
        band = "gray_zone"
    elif score > 0.80:
        band = "strong"
    elif score > 0.65:
        band = "viable"
    elif score >= 0.40:
        band = "gray_zone"
    else:
        band = "weak"
    cog = min(summaries, key=lambda s: s["value"])["rep"]["name"] if summaries else None
    return round(score, 3), band, cog


def _result(component, kind, posture, results, extra=None):
    score, band, cog = _combine(component["elements"], results)
    out = {"component": component["name"], "kind": kind, "posture": posture,
           "score": score, "band": band,
           "elements": [{k: r[k] for k in ("id", "name", "outcome", "value", "how", "by_default")}
                        for r in results],
           "burden_rule_applied": [r["name"] for r in results if r["by_default"]],
           "center_of_gravity": cog}
    if extra:
        out.update(extra)
    return out


def evaluate_claim(component, posture="summary_judgment", branch_effects=None):
    """A claim, gate, or affirmative defense: AND of its element groups."""
    branch_effects = branch_effects or {}
    results = [evaluate_element(el, posture, branch_effects.get(el["id"]))
               for el in component["elements"]]
    out = _result(component, component.get("kind", "claim"), posture, results)
    if component.get("kind") == "gate" and out["band"] in ("not_viable", "weak"):
        out["band"] = "gate_failed"
    return out


def evaluate_argument(argument, posture="summary_judgment", branch_effects=None):
    """An argument: the movant needs every premise group (AND). The
    respondent's OR is the same computation read from the other side:
    defeat any necessary group and the argument falls."""
    branch_effects = branch_effects or {}
    results = [evaluate_element(el, posture, branch_effects.get(el["id"]))
               for el in argument["elements"]]
    return _result(argument, "argument", posture, results,
                   {"necessity": argument.get("necessity", "necessary_to_relief")})


def evaluate_motion(motion, posture="summary_judgment", branch_effects=None):
    """GRANTED iff every necessary argument succeeds, or an alternative
    argument succeeds outright. DENIED iff no path to relief survives.
    Otherwise GRAY — the honest answer when premises are open/default."""
    arg_results = [evaluate_argument(a, posture, branch_effects)
                   for a in motion["arguments"]]
    necessary = [r for r in arg_results if r["necessity"] == "necessary_to_relief"]
    alternatives = [r for r in arg_results if r["necessity"] == "alternative"]
    ok = ("strong", "viable")
    dead = ("not_viable", "weak")
    nec_all_ok = all(r["band"] in ok for r in necessary)
    nec_any_dead = any(r["band"] in dead for r in necessary)
    alt_ok = any(r["band"] in ok for r in alternatives)
    if nec_all_ok or alt_ok:
        outcome = "granted"
    elif nec_any_dead and not alt_ok:
        outcome = "denied"
    else:
        outcome = "gray_zone"
    return {"motion": motion["name"], "outcome": outcome, "arguments": arg_results}


# ---------------------------------------------------------------------
# Case evaluation: gates before merits.
# ---------------------------------------------------------------------

def evaluate_case(case, posture="summary_judgment", branch_effects=None):
    out = []
    for claim in case["claims"]:
        gates = [evaluate_claim(g, posture, branch_effects)
                 for g in claim.get("gates", [])]
        failed_gate = next((g for g in gates if g["band"] == "gate_failed"), None)
        if failed_gate:
            out.append({"component": claim["name"], "kind": "claim",
                        "posture": posture, "score": None, "band": "gate_failed",
                        "failed_gate": failed_gate["component"],
                        "elements": [], "burden_rule_applied": [],
                        "center_of_gravity": failed_gate["center_of_gravity"],
                        "inputs_hash": inputs_hash(claim)})
            continue
        result = evaluate_claim(claim, posture, branch_effects)
        result["gates"] = gates
        if claim.get("remedy_model"):
            result["remedy_result"] = compute_remedy(claim["remedy_model"])
        result["inputs_hash"] = inputs_hash(claim)
        out.append(result)
    return out


# ---------------------------------------------------------------------
# Remedy arithmetic — amounts are data (Layer 1 / the record supplies
# them); the engine only adds, caps, and separates proven from claimed.
# ---------------------------------------------------------------------

def compute_remedy(model):
    lines, low, high = [], 0.0, 0.0
    for c in model["components"]:
        if "formula" in c and c["formula"]["type"] == "per_day":
            f = c["formula"]
            amount = min(f["days"], f.get("cap_days", f["days"])) * f["daily"]
        else:
            amount = float(c["amount"])
        cred = float(c.get("credence", 1.0))
        high += amount
        if cred > 0.50:
            low += amount
        lines.append({"label": c["label"], "amount": round(amount, 2),
                      "credence": cred,
                      "counted_in": "both" if cred > 0.50 else "high_only"})
    return {"documented_or_proven": round(low, 2), "as_claimed": round(high, 2),
            "lines": lines}


# ---------------------------------------------------------------------
# Sensitivity — price the unknowns. For every element not satisfied by
# proof: the outcome if it resolves FOR the proponent, and AGAINST.
# Ranked by swing. This is how a sim run becomes a discovery list.
# ---------------------------------------------------------------------

def sensitivity(component, posture="summary_judgment", evaluator=evaluate_claim):
    import copy
    base = evaluator(component, posture)
    rows = []
    for el in component["elements"]:
        cur = next(r for r in base["elements"] if r["id"] == el["id"])
        if cur["outcome"] == "satisfied" and not cur["by_default"]:
            continue

        def with_judgment(call, credence):
            clone = copy.deepcopy(component)
            for e2 in clone["elements"]:
                if e2["id"] == el["id"]:
                    e2["assessments"] = [{"assessor": "human", "call": call,
                                          "credence": credence}]
            return evaluator(clone, posture)

        up = with_judgment("satisfied", 0.90)
        down = with_judgment("not_satisfied", 0.90)
        rows.append({"element": el["name"],
                     "if_resolved_for": up["band"], "if_resolved_against": down["band"],
                     "swing": round(abs(up["score"] - down["score"]), 3),
                     "gap_refs": el.get("gap_refs", [])})
    rows.sort(key=lambda r: -r["swing"])
    return {"base_band": base["band"], "base_score": base["score"], "levers": rows}


# ---------------------------------------------------------------------
# Determinism
# ---------------------------------------------------------------------

def inputs_hash(payload):
    canonical = json.dumps(payload, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode()).hexdigest()[:16]
