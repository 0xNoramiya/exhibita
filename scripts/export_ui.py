"""Export a recorded run to the static data the UI reads (ui/data/<contest>/).

    .venv/bin/python scripts/export_ui.py              # runs/ -> ui/data/crestal/

index.json holds what the inbox, scoreboard, clusters and evaluation views need for every report;
<id>.json holds what one report's detail view loads on demand: the submitted report, every lane's
attempts and last test file, the model calls with their timings, and an activity log rebuilt from
those calls. Nothing here is invented: every field is read from the evidence bundles, eval.json files
and the contest's ground truth.
"""
import argparse
import json
import subprocess
from pathlib import Path

from exhibit import contests, groundtruth
from exhibit.oracles import SEVERITY_RULES

ROOT = Path(__file__).resolve().parent.parent
REPO = "https://github.com/0xNoramiya/exhibita"
# Other evaluations shown beside the main run: (directory, label, what it tests)
OTHER_EVALS = [
    ("runs-rova", "Rova, held out", "A second Sherlock contest (February 2025), run once after the rules were fixed"),
    ("runs-invalid50", "50 random invalid reports", "Judged-invalid Crestal reports drawn at random"),
    ("runs-synthetic", "Synthetic slop, batch 1", "20 generated false reports; the claim check was tuned on these"),
    ("runs-synthetic2", "Synthetic slop, batch 2", "20 fresh false reports from patterns fixed before generation"),
    ("runs-ablation/12x1", "Ablation: 12 lanes × 1 round", "The default 31 reports with no feedback rounds"),
    ("runs-ablation/1x5", "Ablation: 1 lane × 5 rounds", "The default 31 reports with a single lane"),
    ("runs-ablation/rova-1x5", "Ablation: Rova, 1 lane × 5 rounds", "The held-out contest with a single lane"),
]
IMPACT_LABELS = {"fund_loss": "Fund loss", "fund_lock": "Funds locked", "dos": "Denial of service",
                 "access_control": "Access control", "other": "Other"}


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, text=True).stdout.strip()


def read(path: Path):
    return json.loads(path.read_text()) if path.exists() else None


def measured(impacts: dict | None) -> dict:
    """Harness-measured impacts only; the exhibit_bal:<role>:<token>:<address> entries are raw inputs."""
    return {k.split(":", 1)[1]: v for k, v in (impacts or {}).items() if k.startswith("exhibit_measured:") and v}


def lane_state(a: dict) -> str:
    """Same mapping the live board uses for recorded lanes (ui/src/stream.js)."""
    status = a.get("status")
    if status == "compile_error":
        return "compile_error"
    if status in ("rejected", "timeout"):
        return status
    if status == "infra_error":
        return "error"
    if status == "pass":
        return "impact_measured" if measured(a.get("impacts")) else "passing"
    return "assert_failed" if (a.get("reason") or "").lower().startswith("assert") else "reverted"


def submission(md: str) -> tuple[str, str]:
    """report.md is "<pseudonym>\\n\\n<severity>\\n\\n<markdown>"; return (pseudonym, markdown)."""
    lines = md.split("\n")
    head = [i for i, l in enumerate(lines[:6]) if l.strip()]
    pseudonym = lines[head[0]].strip() if head else ""
    body = "\n".join(lines[head[1] + 1:] if len(head) > 1 else lines).strip()
    return pseudonym, body


def lanes_of(d: Path) -> list[dict]:
    out = []
    for lane in read(d / "lanes.json") or []:
        attempts = []
        for a in lane["attempts"]:
            item = {"round": a["round"], "state": lane_state(a), "score": a.get("score"), "reason": a.get("reason"),
                    "stalled_at": a.get("stalled_at"), "measured": measured(a.get("impacts")), "wall_s": a.get("wall_s")}
            if item["state"] == "compile_error":
                res = read(d / "lanes" / lane["id"] / f"r{a['round']}.result.json") or {}
                item["compile_error"] = (res.get("compile_errors") or "").strip()[:600]
            attempts.append(item)
        code_file = d / "lanes" / lane["id"] / f"r{attempts[-1]['round']}.t.sol" if attempts else None
        out.append({
            "id": lane["id"], "parent": lane.get("parent"), "mutation": lane.get("mutation"),
            "hypothesis": lane.get("hypothesis") or {}, "adapt_poc": lane.get("adapt_poc"), "alive": lane.get("alive"),
            "best": lane.get("best"), "tokens": lane.get("tokens"), "llm_s": lane.get("llm_s"), "attempts": attempts,
            "code": code_file.read_text() if code_file and code_file.exists() else None,
            "code_path": f"runs/{d.name}/lanes/{lane['id']}/r{attempts[-1]['round']}.t.sol" if attempts else None,
        })
    return out


def calls_of(raw: list[dict], v: dict) -> tuple[list[dict], float]:
    if not raw:
        return [], 0.0
    t0 = min(c["started_at"] for c in raw)
    winner = [c for c in raw if c["role"] == "lane" and c["lane"] == v.get("winning_lane")]
    keep_marks = max(winner, key=lambda c: c["started_at"]) if winner else None
    out = []
    for c in sorted(raw, key=lambda c: c["started_at"]):
        out.append({
            "role": c["role"], "lane": c.get("lane"), "started_at": round(c["started_at"] - t0, 3),
            "wall_s": c.get("wall_s"), "ttft_s": c.get("ttft_s"), "prompt_tokens": c.get("prompt_tokens"),
            "completion_tokens": c.get("completion_tokens"), "tokens_per_s": c.get("tokens_per_s"),
            "model": (c.get("model_served") or "").split("/")[-1], "cost_usd": c.get("cost_usd"), "ok": c.get("ok"),
            "error": (c.get("error") or "")[:200] or None,
            **({"stream_marks": c.get("stream_marks")} if c is keep_marks else {}),
        })
    return out, t0


REJECTIONS = {
    "fix_generation_failed": "the fix proposal was not valid JSON",
    "misaligned": "the exploit is not about the claimed functions",
    "needs_trusted_admin": "the exploit needs the trusted admin",
    "not_fix_fail": "the exploit still passes after the fix",
    "claim_mismatch": "the claim check says it proves a different bug",
}


def activity(v: dict, calls: list[dict], lanes: list[dict], fingerprint: dict | None) -> list[dict]:
    """Rebuild the report's timeline from its timed model calls and lane attempts."""
    log = []
    add = lambda t, kind, text: log.append({"t": round(max(t, 0), 2), "kind": kind, "text": text})  # noqa: E731
    by_role = lambda role: [c for c in calls if c["role"] == role]  # noqa: E731
    for c in by_role("extract"):
        add(c["started_at"] + c["wall_s"], "claim", f"Claim extracted from the report ({c['completion_tokens']} tokens, {c['model']})")
    seeds = [l for l in lanes if not l["parent"]]
    first_lane = min((c["started_at"] for c in by_role("lane")), default=None)
    for c in by_role("plan"):
        adapt = sum(1 for l in seeds if l["adapt_poc"])
        end = c["started_at"] + c["wall_s"]
        add(min(end, first_lane - 0.01) if first_lane is not None else end, "plan", f"Planner proposed {len(seeds) - adapt} attack hypotheses"
            + (f", plus {adapt} lane adapting the report's own PoC" if adapt else ""))
    # lane calls in start order are that lane's attempts in round order
    lane_calls = {}
    for c in by_role("lane"):
        lane_calls.setdefault(c["lane"], []).append(c)
    rounds: dict[int, dict] = {}
    for l in lanes:
        for a, c in zip(l["attempts"], lane_calls.get(l["id"], [])):
            r = rounds.setdefault(a["round"], {"start": [], "end": [], "states": [], "branches": []})
            r["start"].append(c["started_at"])
            r["end"].append(c["started_at"] + c["wall_s"])
            r["states"].append(a["state"])
        if l["parent"] and l["attempts"]:
            rounds.setdefault(l["attempts"][0]["round"], {"start": [], "end": [], "states": [], "branches": []})["branches"].append(l)
    fixes = by_role("fix")
    starts = sorted((n, min(r["start"])) for n, r in rounds.items() if r["start"])
    names = {"impact_measured": ("impact measured",) * 2, "passing": ("passed with no impact",) * 2,
             "compile_error": ("compile error", "compile errors"), "reverted": ("reverted",) * 2,
             "assert_failed": ("assertion failure", "assertion failures"), "timeout": ("timeout", "timeouts"),
             "error": ("error", "errors")}
    results_at = {}
    for i, (n, start) in enumerate(starts):
        r = rounds[n]
        add(start, "round", f"Round {n}: {len(r['start'])} lanes writing tests")
        for b in r["branches"]:
            add(start, "branch", f"{b['id']} branched from {b['parent']}: {b['mutation']}")
        gen_end = max(r["end"])
        later = [c["started_at"] for c in fixes if c["started_at"] >= gen_end] + [s for _, s in starts[i + 1:]] + [v["wall_s"]]
        results_at[n] = min(later)
        counts = {s: r["states"].count(s) for s in dict.fromkeys(r["states"])}
        add(results_at[n], "results", f"Round {n} results: "
            + ", ".join(f"{k} {names.get(s, (s, s))[k > 1]}" for s, k in sorted(counts.items(), key=lambda x: -x[1])))
    rejected = {(x["lane"], x["round"]): x for x in v.get("rejected_candidates") or []}

    def round_at(t):
        done = [n for n, at in results_at.items() if at <= t + 0.01]
        return max(done) if done else None
    fix_groups: dict[tuple, list] = {}
    for c in fixes:
        fix_groups.setdefault((c["lane"], round_at(c["started_at"])), []).append(c)
    winner = (v.get("winning_lane"), v.get("winning_round"))
    for (lane, rnd), group in fix_groups.items():
        for k, c in enumerate(group, 1):
            add(c["started_at"], "fix", f"Proposing a minimal fix for {lane}'s passing exploit"
                + (f" (attempt {k})" if len(group) > 1 else ""))
        end = group[-1]["started_at"] + group[-1]["wall_s"]
        if (lane, rnd) in rejected:
            x = rejected.pop((lane, rnd))
            add(end, "rejected", f"{lane} rejected: {REJECTIONS.get(x['verdict'], x['verdict'])}")
        elif (lane, rnd) == winner and v["verdict"] != "UNCONFIRMED":
            where = ", ".join((fingerprint or {}).get("fix_locations") or v.get("fix_locations") or [])
            add(end, "verified", f"{lane}'s exploit passes on the original code and fails after the fix ({where})")
    for (lane, rnd), x in rejected.items():
        add(results_at.get(rnd, v["wall_s"]), "rejected", f"{lane} rejected: {REJECTIONS.get(x['verdict'], x['verdict'])}")
    cm = v.get("claim_match")
    if cm and cm.get("same_bug") is not None:
        add(v["wall_s"], "claim", ("Claim check: same bug. " if cm["same_bug"] else "Claim check vetoed: different bug. ")
            + cm.get("reason", ""))
    if v["verdict"] == "UNCONFIRMED":
        add(v["wall_s"], "verdict", f"Unconfirmed: {v.get('stop_reason')}")
    else:
        sev = f"measured {v.get('measured_severity')} by rule {v.get('severity_rule')}"
        dup = f", same trace as #{v['duplicate_of']}" if v.get("duplicate_of") else ""
        add(v["wall_s"], "verdict", f"{v['verdict'].replace('_', ' ').capitalize()}: {sev}{dup}")
    return sorted(log, key=lambda e: e["t"])


def verdict_summary(v: dict, d: Path) -> dict:
    keep = ["verdict", "claimed_severity", "measured_severity", "severity_rule", "measured_impact", "conditions",
            "duplicate_of", "duplicate_similarity", "fix_locations", "fix_root_cause", "base_tests", "winning_lane",
            "winning_round", "rounds_run", "attempts", "lanes", "closest", "stop_reason", "wall_s", "tokens",
            "claim_match", "finished_at"]
    out = {k: v.get(k) for k in keep}
    vp = v.get("vuln_pass") or {}
    out["token_decimals"] = (v.get("impacts") or {}).get("token_decimals", 18)
    out["vuln_pass"] = vp and {"status": vp.get("status"), "gas": vp.get("gas"), "impacts": measured(vp.get("impacts")),
                               "calls": vp.get("calls")}
    ff = v.get("fix_fail") or {}
    out["fix_fail"] = ff and {"status": ff.get("status"), "reason": ff.get("reason")}
    out["rejected"] = len(v.get("rejected_candidates") or [])
    llm = v.get("llm") or {}
    out["llm"] = {k: llm.get(k) for k in ("calls", "prompt_tokens", "completion_tokens", "median_tokens_per_s", "models_served")}
    verified = v["verdict"] != "UNCONFIRMED"
    out["poc"] = (d / "poc.t.sol").read_text() if verified and (d / "poc.t.sol").exists() else None
    out["fix_diff"] = (d / "fix.diff").read_text() if verified and (d / "fix.diff").exists() else None
    out["fingerprint"] = read(d / "fingerprint.json") if verified else None
    return out


def headline(e: dict) -> dict:
    sp = e["speed"]
    return {
        "reports": e["n_reports"], "valid": e["n_valid"], "invalid": e["n_invalid"],
        "verified": e["recall_valid_exploit_verified"], "flagged": e["false_confirmation"],
        "severity": {k: e["severity_agreement"][k] for k in ("value", "agree", "of")},
        "verdict_counts": e["verdict_counts"], "lanes": e["run"].get("lanes"), "rounds": e["run"].get("rounds"),
        "tokens": sp["prompt_tokens"] + sp["completion_tokens"], "cost_usd": sp.get("cost_usd_reported"),
        "median_wall_s": sp.get("median_wall_s_per_report"), "contest": e["contest"],
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", default="runs")
    ap.add_argument("--contest", default="crestal")
    ap.add_argument("--out", default=None, help="default: ui/data/<contest>/")
    a = ap.parse_args()
    runs = ROOT / a.runs
    out = Path(a.out) if a.out else ROOT / "ui" / "data" / a.contest
    out.mkdir(parents=True, exist_ok=True)
    contest = contests.get(a.contest)
    gt = groundtruth.load(a.contest)
    truth = gt["reports"]
    meta = read(runs / "run.json")
    ev = read(runs / "eval.json")
    pinned = git("log", "-1", "--format=%H", "--", a.runs)  # evidence links stay valid after later edits
    reports = []
    for rid in meta["ids"]:
        d = runs / rid
        v = read(d / "verdict.json")
        claim = read(d / "claim.json") or {}
        t = truth.get(rid, {})
        raw_calls = read(d / "llm_calls.json") or []
        calls, started = calls_of(raw_calls, v)
        lanes = lanes_of(d)
        pseudonym, body = submission((d / "report.md").read_text()) if (d / "report.md").exists() else ("", "")
        reports.append({
            "rid": rid, "title": v.get("title") or t.get("title"), "pseudonym": t.get("pseudonym") or pseudonym,
            "claimed": v.get("claimed_severity") or t.get("claimed_severity"),
            "truth": {k: t.get(k) for k in ("status", "family", "final_severity", "tier")},
            "labels": t.get("labels") or [],
            "claim": {"impact_type": IMPACT_LABELS.get(claim.get("impact_type"), claim.get("impact_type")),
                      "claimed_impact": claim.get("claimed_impact"), "target_functions": claim.get("target_functions"),
                      "target_contracts": claim.get("target_contracts"), "has_coded_poc": claim.get("has_coded_poc")},
            "started_at": round(started, 1) if started else None,
            "verdict": verdict_summary(v, d),
            "lane_summary": [{"id": l["id"], "state": l["attempts"][-1]["state"] if l["attempts"] else "queued",
                              "round": l["attempts"][-1]["round"] if l["attempts"] else 0} for l in lanes],
        })
        (out / f"{rid}.json").write_text(json.dumps({
            "rid": rid, "submission": body, "claim": claim, "lanes": lanes, "calls": calls,
            "log": activity(v, calls, lanes, read(d / "fingerprint.json")),
            "reproduce": (d / "reproduce.sh").read_text() if (d / "reproduce.sh").exists() else None,
        }, separators=(",", ":")))
    families = {f["label"]: {"title": f["title"], "severity": f["severity"], "source": f["source"],
                             "found_by": len(f.get("found_by") or [])} for f in gt.get("final_report") or []}
    others = []
    for path, label, about in OTHER_EVALS:
        e = read(ROOT / path / "eval.json")
        if e:
            others.append({"id": path, "label": label, "about": about, "held_out": e["contest"] != a.contest,
                           "href": f"{REPO}/blob/{pinned}/{path}/eval.md", **headline(e)})
    keep = ["recall_valid_strict", "recall_valid_exploit_verified", "false_confirmation", "severity_agreement",
            "per_family", "verdict_counts", "winning_round", "winning_lane", "cost_by_class", "speed", "n_reports",
            "n_valid", "n_invalid"]
    clustering = {k: ev["clustering"][k] for k in ("trace", "text_tfidf", "threshold_trace", "threshold_text",
                                                    "trace_clusters", "text_clusters_all")}
    index = {
        "contest": {"id": a.contest, "name": "Crestal Network", "platform": "Sherlock", "date": "March 2025",
                    "code_repo": contest.code_repo.removesuffix(".git"), "code_commit": contest.code_commit,
                    "project_dir": contest.project_dir, "judging": f"https://github.com/{contest.judging_repo}"},
        "run": {"set": meta.get("set"), "lanes": meta["lanes"], "rounds": meta["rounds"], "model": meta.get("model"),
                "started_at": meta.get("started_at"), "wall_s": meta.get("wall_s"),
                "evidence": f"{REPO}/tree/{pinned}/{a.runs}", "files": f"{REPO}/blob/{pinned}/{a.runs}",
                "eval_md": f"{REPO}/blob/{pinned}/{a.runs}/eval.md",
                "forge_runs": sum(r["verdict"]["attempts"] or 0 for r in reports)},
        "rules": {r: {"when": when, "severity": sev} for r, when, sev in SEVERITY_RULES},
        "families": families,
        "eval": {**{k: ev[k] for k in keep}, "clustering": clustering},
        "other_evals": others,
        "reports": reports,
    }
    (out / "index.json").write_text(json.dumps(index, separators=(",", ":")))
    size = sum(p.stat().st_size for p in out.glob("*.json"))
    print(f"{len(reports)} reports -> {out} ({size / 1e6:.2f} MB, index {(out / 'index.json').stat().st_size / 1e3:.0f} kB)")


if __name__ == "__main__":
    main()
