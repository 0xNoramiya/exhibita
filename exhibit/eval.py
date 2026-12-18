"""Metrics vs ground truth -> runs/eval.json + runs/eval.md."""

from __future__ import annotations

import json
import statistics
from collections import Counter
from itertools import combinations
from math import comb
from pathlib import Path

from . import fingerprint as fpm
from . import groundtruth, oracles
from .config import RUNS_DIR, Config

VERIFIED_EXPLOIT = {"CONFIRMED", "SEVERITY_MISMATCH", "DUPLICATE_BY_TRACE"}


def critical_path(calls_path: Path, wall_s: float) -> dict | None:
    """LLM time on a report's critical path, recorded vs at a simulated 100 tok/s.

    Lane calls of one round run in parallel and start within seconds of each other; a round is
    bounded by its slowest lane. extract / plan / fix calls are sequential. At 100 tok/s a call takes
    its recorded TTFT + completion_tokens / 100. Forge time is unchanged, so
    simulated wall = recorded wall - recorded LLM critical path + simulated LLM critical path."""
    if not calls_path.exists():
        return None
    calls = json.loads(calls_path.read_text())
    if not calls:
        return None
    sim = lambda c: (c.get("ttft_s") or 0) + c["completion_tokens"] / 100
    lanes = sorted((c for c in calls if c["role"] == "lane"), key=lambda c: c["started_at"])
    groups, prev = [], None
    for c in lanes:
        if prev is None or c["started_at"] - prev > 5:
            groups.append([])
        groups[-1].append(c)
        prev = c["started_at"]
    seq = [c for c in calls if c["role"] != "lane"]
    real = sum(max(c["wall_s"] for c in g) for g in groups) + sum(c["wall_s"] for c in seq)
    simt = sum(max(sim(c) for c in g) for g in groups) + sum(sim(c) for c in seq)
    return {"real_llm": real, "sim_llm": simt, "sim_wall": wall_s - real + simt, "rounds": len(groups)}


def pairwise(pred: dict[str, str], truth: dict[str, str]) -> dict:
    """Pairwise precision/recall/F1 of 'same cluster' decisions over the common items."""
    items = sorted(set(pred) & set(truth))
    tp = fp = fn = 0
    for a, b in combinations(items, 2):
        p, t = pred[a] == pred[b], truth[a] == truth[b]
        tp += p and t
        fp += p and not t
        fn += t and not p
    prec = tp / (tp + fp) if tp + fp else None
    rec = tp / (tp + fn) if tp + fn else None
    f1 = 2 * prec * rec / (prec + rec) if prec and rec else None
    return {"items": len(items), "tp": tp, "fp": fp, "fn": fn, "precision": prec, "recall": rec, "f1": f1}


def adjusted_rand(pred: dict[str, str], truth: dict[str, str]) -> float | None:
    items = sorted(set(pred) & set(truth))
    n = len(items)
    if n < 2:
        return None
    cont = Counter((pred[i], truth[i]) for i in items)
    a = Counter(pred[i] for i in items)
    b = Counter(truth[i] for i in items)
    sum_ij = sum(comb(v, 2) for v in cont.values())
    sum_a = sum(comb(v, 2) for v in a.values())
    sum_b = sum(comb(v, 2) for v in b.values())
    expected = sum_a * sum_b / comb(n, 2)
    max_idx = (sum_a + sum_b) / 2
    if max_idx == expected:
        return 1.0 if sum_ij == expected else 0.0
    return (sum_ij - expected) / (max_idx - expected)


def _pct(xs: list[float], q: float):
    if not xs:
        return None
    xs = sorted(xs)
    return xs[min(len(xs) - 1, int(q * len(xs)))]


def load_verdicts(ids: list[str], runs_dir: Path = RUNS_DIR) -> dict[str, dict]:
    out = {}
    for rid in ids:
        p = runs_dir / rid / "verdict.json"
        if p.exists():
            out[rid] = json.loads(p.read_text())
    return out


def evaluate(contest: str, ids: list[str], cfg: Config, runs_dir: Path = RUNS_DIR, run_meta: dict | None = None) -> dict:
    gt = groundtruth.load(contest)["reports"]
    verdicts = load_verdicts(ids, runs_dir)
    truth = {rid: gt[rid] for rid in ids if rid in gt}
    valid = [r for r in ids if truth.get(r, {}).get("status") in ("canonical", "duplicate")]
    invalid = [r for r in ids if truth.get(r, {}).get("status") in ("invalid", "low")]
    vd = lambda r: verdicts.get(r, {}).get("verdict")

    rec_strict = [r for r in valid if vd(r) in ("CONFIRMED", "SEVERITY_MISMATCH")]
    rec_any = [r for r in valid if vd(r) in VERIFIED_EXPLOIT]
    flag_notes = groundtruth.FLAG_NOTES.get(contest, {})
    order = list(groundtruth.FLAG_CATEGORIES)
    false_conf = sorted((r for r in invalid if vd(r) in VERIFIED_EXPLOIT),
                        key=lambda r: (order.index(flag_notes[r][0]) if r in flag_notes else len(order), int(r)))
    per_family: dict[str, dict] = {}
    for r in valid:
        fam = truth[r]["family"]
        d = per_family.setdefault(fam, {"reports": 0, "verified": 0, "ids": []})
        d["reports"] += 1
        d["verified"] += vd(r) in VERIFIED_EXPLOIT
        d["ids"].append({"id": r, "verdict": vd(r)})

    sev_rows = []
    for r in valid:
        v = verdicts.get(r)
        if v and v.get("measured_severity") and v.get("verdict") in VERIFIED_EXPLOIT:
            sev_rows.append({"id": r, "measured": v["measured_severity"], "final": truth[r]["final_severity"],
                             "claimed": oracles.normalize_severity(truth[r]["claimed_severity"]), "rule": v.get("severity_rule")})
    sev_agree = sum(1 for x in sev_rows if x["measured"] == x["final"])
    claimed_agree = sum(1 for r in valid if oracles.normalize_severity(truth[r]["claimed_severity"]) == truth[r]["final_severity"])

    fam_of = {r: truth[r]["family"] for r in valid}
    trace_pred = {}
    for r in ids:
        v = verdicts.get(r)
        if v and v["verdict"] in VERIFIED_EXPLOIT:
            trace_pred[r] = v.get("duplicate_of") or r
    common = [r for r in valid if r in trace_pred]
    trace_scores = {"pairwise": pairwise({r: trace_pred[r] for r in common}, fam_of), "ari": adjusted_rand({r: trace_pred[r] for r in common}, fam_of)}

    docs = {r: fpm.report_text_for_baseline(groundtruth.report_file(contest, r).read_text(errors="replace")) for r in ids}
    order = sorted(ids, key=int)
    text_all = fpm.cluster_text(order, docs, cfg.cluster.text_threshold)
    text_pred_all = {a.item: a.canonical for a in text_all.assignments}
    text_common = fpm.cluster_text([r for r in order if r in common], docs, cfg.cluster.text_threshold)
    text_pred_common = {a.item: a.canonical for a in text_common.assignments}
    # Over all reports (valid + invalid), an invalid report gets its own singleton truth label.
    fam_all = {r: (truth[r]["family"] or f"solo-{r}") for r in ids if r in truth}
    text_scores = {
        "common_subset": {"pairwise": pairwise(text_pred_common, fam_of), "ari": adjusted_rand(text_pred_common, fam_of)},
        "all_valid": {"pairwise": pairwise({r: text_pred_all[r] for r in valid}, fam_of), "ari": adjusted_rand({r: text_pred_all[r] for r in valid}, fam_of)},
        "all_reports": {"pairwise": pairwise(text_pred_all, fam_all), "ari": adjusted_rand(text_pred_all, fam_all)},
    }

    walls = [v["wall_s"] for v in verdicts.values() if v.get("wall_s")]
    calls = []
    for r in ids:
        p = runs_dir / r / "llm_calls.json"
        if p.exists():
            calls += json.loads(p.read_text())
    tps = [c["tokens_per_s"] for c in calls if c.get("tokens_per_s")]
    by_role = {}
    for role in sorted({c["role"] for c in calls}):
        xs = [c["tokens_per_s"] for c in calls if c["role"] == role and c.get("tokens_per_s")]
        by_role[role] = {"calls": sum(1 for c in calls if c["role"] == role), "p50_tps": _pct(xs, 0.5), "p90_tps": _pct(xs, 0.9),
                         "p50_ttft": _pct([c["ttft_s"] for c in calls if c["role"] == role and c.get("ttft_s") is not None], 0.5)}
    confirmed_walls = [v["wall_s"] for v in verdicts.values() if v["verdict"] in VERIFIED_EXPLOIT]
    crit = {r: critical_path(runs_dir / r / "llm_calls.json", verdicts[r].get("wall_s") or 0) for r in verdicts}
    crit = {r: c for r, c in crit.items() if c}
    speed = {
        "reports_with_verdict": len(verdicts),
        "median_wall_s_per_report": statistics.median(walls) if walls else None,
        "median_wall_s_to_verified_exploit": statistics.median(confirmed_walls) if confirmed_walls else None,
        "total_wall_s_sum": round(sum(walls), 1),
        "llm_calls": len(calls),
        "prompt_tokens": sum(c["prompt_tokens"] for c in calls),
        "completion_tokens": sum(c["completion_tokens"] for c in calls),
        "tokens_per_s": {"p10": _pct(tps, 0.1), "p50": _pct(tps, 0.5), "p90": _pct(tps, 0.9), "max": max(tps) if tps else None},
        "by_role": by_role,
        "models_served": dict(Counter(c.get("model_served") for c in calls if c.get("model_served"))),
        "cost_usd_reported": round(sum(c.get("cost_usd") or 0.0 for c in calls), 4),
        "calls_with_cost": sum(1 for c in calls if c.get("cost_usd")),
        "reasoning_tokens": sum(c.get("reasoning_tokens") or 0 for c in calls),
        "cached_prompt_tokens": sum(c.get("cached_prompt_tokens") or 0 for c in calls),
        "usage_reported_share": (sum(1 for c in calls if c.get("usage_reported")) / len(calls)) if calls else None,
        # what the same completion tokens would take at 100 tok/s, sequentially per lane-round
        "simulated_100tps_llm_s": round(sum(c["completion_tokens"] for c in calls) / 100, 1),
        "real_llm_s_sum": round(sum(c["wall_s"] for c in calls), 1),
        # per-report critical path (rounds bounded by their slowest lane + sequential calls)
        "median_llm_critical_path_s": statistics.median(c["real_llm"] for c in crit.values()) if crit else None,
        "median_llm_critical_path_100tps_s": statistics.median(c["sim_llm"] for c in crit.values()) if crit else None,
        "median_wall_s_simulated_100tps": statistics.median(c["sim_wall"] for c in crit.values()) if crit else None,
        "median_wall_s_simulated_100tps_verified": statistics.median(crit[r]["sim_wall"] for r in crit if verdicts[r]["verdict"] in VERIFIED_EXPLOIT) if crit else None,
    }

    rows = []
    for r in ids:
        v, t = verdicts.get(r, {}), truth.get(r, {})
        rows.append({"id": r, "truth": t.get("status"), "family": t.get("family"), "final_severity": t.get("final_severity"),
                     "claimed": t.get("claimed_severity"), "tier": t.get("tier"), "verdict": v.get("verdict"),
                     "measured_severity": v.get("measured_severity"), "duplicate_of": v.get("duplicate_of"),
                     "rounds": v.get("rounds_run"), "attempts": v.get("attempts"), "wall_s": v.get("wall_s"), "tokens": v.get("tokens"),
                     "stalled_at": ((v.get("closest") or {}).get("stalled_at") if v.get("verdict") == "UNCONFIRMED" else None)})

    result = {
        "contest": contest,
        "run": run_meta or {},
        "n_reports": len(ids), "n_valid": len(valid), "n_invalid": len(invalid), "n_with_verdict": len(verdicts),
        "verdict_counts": dict(Counter(v["verdict"] for v in verdicts.values())),
        "recall_valid_strict": {"value": len(rec_strict) / len(valid) if valid else None, "hits": len(rec_strict), "of": len(valid),
                                "definition": "CONFIRMED or SEVERITY_MISMATCH"},
        "recall_valid_exploit_verified": {"value": len(rec_any) / len(valid) if valid else None, "hits": len(rec_any), "of": len(valid),
                                          "definition": "CONFIRMED, SEVERITY_MISMATCH or DUPLICATE_BY_TRACE (all mean a fix-fail-verified exploit)"},
        "per_family": per_family,
        "false_confirmation": {"rate": len(false_conf) / len(invalid) if invalid else None, "ids": false_conf, "of": len(invalid),
                               "note": "judged-invalid reports that got a verified exploit; each is flagged for human review",
                               "reviewed": {r: list(flag_notes[r]) for r in false_conf if r in flag_notes}},
        "cost_by_class": {
            "valid": _cost(valid, verdicts, runs_dir), "invalid": _cost(invalid, verdicts, runs_dir),
            "invalid, flagged": _cost([r for r in invalid if vd(r) in VERIFIED_EXPLOIT], verdicts, runs_dir),
            "invalid, UNCONFIRMED": _cost([r for r in invalid if vd(r) not in VERIFIED_EXPLOIT], verdicts, runs_dir),
        },
        "winning_round": dict(sorted(Counter(v.get("winning_round") for v in verdicts.values() if v["verdict"] in VERIFIED_EXPLOIT).items())),
        "winning_lane": dict(Counter(v.get("winning_lane") for v in verdicts.values() if v["verdict"] in VERIFIED_EXPLOIT).most_common()),
        "severity_agreement": {"value": sev_agree / len(sev_rows) if sev_rows else None, "agree": sev_agree, "of": len(sev_rows), "rows": sev_rows,
                               "claimed_vs_final_baseline": {"agree": claimed_agree, "of": len(valid)}},
        "clustering": {"trace": trace_scores, "text_tfidf": text_scores, "threshold_trace": cfg.cluster.threshold, "threshold_text": cfg.cluster.text_threshold,
                       "trace_clusters": _groups(trace_pred), "text_clusters_all": _groups(text_pred_all)},
        "speed": speed,
        "rows": rows,
    }
    (runs_dir / "eval.json").write_text(json.dumps(result, indent=1, default=str))
    (runs_dir / "eval.md").write_text(render_md(result))
    return result


def _cost(ids: list[str], verdicts: dict[str, dict], runs_dir: Path) -> dict:
    """Tokens and provider-reported cost per report, for one class of reports."""
    per = []
    for r in ids:
        p = runs_dir / r / "llm_calls.json"
        if r in verdicts and p.exists():
            calls = json.loads(p.read_text())
            per.append({"tokens": sum(c["prompt_tokens"] + c["completion_tokens"] for c in calls),
                        "completion": sum(c["completion_tokens"] for c in calls),
                        "cost": sum(c.get("cost_usd") or 0.0 for c in calls), "wall_s": verdicts[r].get("wall_s") or 0.0})
    if not per:
        return {"reports": 0}
    return {"reports": len(per),
            "median_tokens": statistics.median(x["tokens"] for x in per),
            "median_completion_tokens": statistics.median(x["completion"] for x in per),
            "mean_cost_usd": round(sum(x["cost"] for x in per) / len(per), 4),
            "total_cost_usd": round(sum(x["cost"] for x in per), 2),
            "median_wall_s": statistics.median(x["wall_s"] for x in per)}


def _groups(pred: dict[str, str]) -> dict[str, list[str]]:
    g: dict[str, list[str]] = {}
    for k, c in pred.items():
        g.setdefault(c, []).append(k)
    return {k: sorted(v, key=int) for k, v in g.items()}


def _flags(fc: dict) -> str:
    if not fc["ids"]:
        return ""
    reviewed = fc["reviewed"]
    if len(fc["ids"]) > 8:
        counts = Counter(reviewed[i][0] if i in reviewed else "not reviewed" for i in fc["ids"])
        return " (" + "; ".join(f"{n} {cat}" for cat, n in counts.items()) + "; see Flagged for review)"
    return ": " + ", ".join(f"#{i}" + (" (most likely a judging miss)" if "judging miss" in reviewed.get(i, ("", ""))[1] else "")
                            for i in fc["ids"]) + " (see Flagged for review)"


def _f(x, pct=False, nd=2):
    if x is None:
        return "n/a"
    return f"{100 * x:.0f}%" if pct else f"{x:.{nd}f}" if isinstance(x, float) else str(x)


def render_md(r: dict) -> str:
    s = r["speed"]
    L = [f"# Exhibit A evaluation: {r['contest']}", ""]
    if r.get("run"):
        L += [f"Run: `{json.dumps(r['run'])}`", ""]
    L += [
        f"{r['n_reports']} reports ({r['n_valid']} valid: canonicals + duplicates, {r['n_invalid']} judged invalid/low). "
        f"Verdicts: {', '.join(f'{k} {v}' for k, v in sorted(r['verdict_counts'].items()))}.", "",
        "## Headline", "",
        "| Metric | Value |", "|---|---|",
        f"| Valid reports with a fix-fail-verified exploit | {_f(r['recall_valid_exploit_verified']['value'], True)} ({r['recall_valid_exploit_verified']['hits']}/{r['recall_valid_exploit_verified']['of']}) |",
        f"| ...of which first in their trace cluster (CONFIRMED or SEVERITY_MISMATCH) | {r['recall_valid_strict']['hits']}; the other {r['recall_valid_exploit_verified']['hits'] - r['recall_valid_strict']['hits']} are DUPLICATE_BY_TRACE |",
        f"| Judged-invalid reports flagged for review (verified exploit) | {len(r['false_confirmation']['ids'])}/{r['false_confirmation']['of']}{_flags(r['false_confirmation'])} |",
        f"| Severity agreement with final judging (verified exploits) | {_f(r['severity_agreement']['value'], True)} ({r['severity_agreement']['agree']}/{r['severity_agreement']['of']}) |",
        f"| Baseline: submitter-claimed severity vs final judging | {r['severity_agreement']['claimed_vs_final_baseline']['agree']}/{r['severity_agreement']['claimed_vs_final_baseline']['of']} |",
        f"| Duplicate clustering, trace-based (pairwise P / R, ARI) | {_f(r['clustering']['trace']['pairwise']['precision'])} / {_f(r['clustering']['trace']['pairwise']['recall'])}, ARI {_f(r['clustering']['trace']['ari'])} (n={r['clustering']['trace']['pairwise']['items']}) |",
        f"| Duplicate clustering, text TF-IDF on the same reports | {_f(r['clustering']['text_tfidf']['common_subset']['pairwise']['precision'])} / {_f(r['clustering']['text_tfidf']['common_subset']['pairwise']['recall'])}, ARI {_f(r['clustering']['text_tfidf']['common_subset']['ari'])} |",
        f"| Text TF-IDF over all reports (invalid ones as singletons) | {_f(r['clustering']['text_tfidf']['all_reports']['pairwise']['precision'])} / {_f(r['clustering']['text_tfidf']['all_reports']['pairwise']['recall'])}, ARI {_f(r['clustering']['text_tfidf']['all_reports']['ari'])} |",
        f"| Median wall time to verdict per report | {_f(s['median_wall_s_per_report'], nd=1)} s |",
        f"| Median wall time to a verified exploit | {_f(s['median_wall_s_to_verified_exploit'], nd=1)} s |",
        f"| Decode speed tokens/s (p10 / p50 / p90 / max) | {_f(s['tokens_per_s']['p10'], nd=0)} / {_f(s['tokens_per_s']['p50'], nd=0)} / {_f(s['tokens_per_s']['p90'], nd=0)} / {_f(s['tokens_per_s']['max'], nd=0)} |",
        f"| Total tokens (prompt + completion) | {s['prompt_tokens']:,} + {s['completion_tokens']:,} in {s['llm_calls']} calls |",
        f"| Provider-reported cost (calls that reported it) | ${s['cost_usd_reported']:.2f} ({s['calls_with_cost']}/{s['llm_calls']} calls) |",
        f"| Models served by Nexus Auto | {', '.join(f'{k} ({v})' for k, v in s['models_served'].items()) or 'n/a'} |",
        "",
    ]
    if r["false_confirmation"]["ids"]:
        L += ["## Flagged for review", "", "Judged-invalid reports with a verified exploit. Exhibit A never marks a report invalid, so "
              "each of these goes to a human with its evidence bundle.", ""]
        reviewed = r["false_confirmation"]["reviewed"]
        for cat, meaning in [*groundtruth.FLAG_CATEGORIES.items(), ("not reviewed", "not reviewed yet")]:
            ids = [i for i in r["false_confirmation"]["ids"] if reviewed.get(i, ["not reviewed"])[0] == cat]
            if ids:
                L += [f"**{cat}** ({len(ids)}): {meaning}", ""]
                L += [f"- #{i}: {reviewed[i][1]}" if i in reviewed else f"- #{i}" for i in ids]
                L.append("")
    L += ["## Cost by report class", "", "| Class | Reports | Median tokens | Median completion tokens | Mean cost | Total cost | Median wall s |",
          "|---|---|---|---|---|---|---|"]
    for cls, d in r["cost_by_class"].items():
        if d["reports"]:
            L.append(f"| {cls} | {d['reports']} | {d['median_tokens']:,.0f} | {d['median_completion_tokens']:,.0f} | ${d['mean_cost_usd']:.3f} | "
                     f"${d['total_cost_usd']:.2f} | {d['median_wall_s']:.0f} |")
    L += ["", "## Round of the verified exploit", "",
          "| Round | Verified exploits |", "|---|---|"] + [f"| {k} | {v} |" for k, v in r["winning_round"].items()]
    L += ["", f"Winning lane: {', '.join(f'{k} {v}' for k, v in r['winning_lane'].items()) or 'n/a'}. "
          "L00 carries the planner's first hypothesis.", ""]
    L += [
        "## Per valid issue family", "", "| Family | Reports | Verified exploit | Verdicts |", "|---|---|---|---|",
    ]
    for fam, d in sorted(r["per_family"].items()):
        L.append(f"| {fam} | {d['reports']} | {d['verified']} | {', '.join(f'#{x['id']} {x['verdict']}' for x in d['ids'])} |")
    L += ["", "## Every report", "", "| # | Truth | Family | Final sev | Claimed | Verdict | Measured sev | Dup of | Rounds | Attempts | Wall s | Tokens | Stalled at (UNCONFIRMED) |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for x in r["rows"]:
        L.append(f"| {x['id']} | {x['truth']} ({x['tier']}) | {x['family'] or ''} | {x['final_severity']} | {x['claimed']} | {x['verdict'] or 'not run'} | "
                 f"{x['measured_severity'] or ''} | {x['duplicate_of'] or ''} | {x['rounds'] or ''} | {x['attempts'] or ''} | {x['wall_s'] or ''} | "
                 f"{x['tokens'] or ''} | {(x['stalled_at'] or '').replace('|', '/')[:90]} |")
    L += ["", "## Speed by role", "", "| Role | Calls | p50 tok/s | p90 tok/s | p50 TTFT s |", "|---|---|---|---|---|"]
    for role, d in s["by_role"].items():
        L.append(f"| {role} | {d['calls']} | {_f(d['p50_tps'], nd=0)} | {_f(d['p90_tps'], nd=0)} | {_f(d['p50_ttft'])} |")
    L += ["", "Speed on the critical path (per report, median): each round is bounded by its slowest lane; "
          "extract/plan/fix calls are sequential; forge time is the same in both columns.", "",
          "| | Recorded on Fireworks | Simulated at 100 tok/s (same tokens) |", "|---|---|---|",
          f"| LLM critical path per report | {_f(s.get('median_llm_critical_path_s'), nd=0)} s | {_f(s.get('median_llm_critical_path_100tps_s'), nd=0)} s |",
          f"| Wall time to verdict per report | {_f(s['median_wall_s_per_report'], nd=0)} s | {_f(s.get('median_wall_s_simulated_100tps'), nd=0)} s |",
          f"| Wall time to a verified exploit | {_f(s['median_wall_s_to_verified_exploit'], nd=0)} s | {_f(s.get('median_wall_s_simulated_100tps_verified'), nd=0)} s |",
          "", f"Sum over all calls (they overlap): {s['real_llm_s_sum']:,} s recorded vs {s['simulated_100tps_llm_s']:,} s of completion at 100 tok/s.", "",
          "## Clusters", "", "Trace-based (canonical: members):", ""]
    for k, v in r["clustering"]["trace_clusters"].items():
        L.append(f"- {k}: {', '.join(v)}")
    L += ["", "Text TF-IDF over all reports (clusters with more than one member):", ""]
    for k, v in r["clustering"]["text_clusters_all"].items():
        if len(v) > 1:
            L.append(f"- {k}: {', '.join(v)}")
    L += ["", "Ground-truth tiers: gold = GitHub/final report; verified = hand-read root cause; silver = signature rules (not used in this set). See NOTES.md."]
    return "\n".join(L) + "\n"
