"""Final verdict + evidence bundle.

Exactly one verdict per report:
  CONFIRMED            PoC passes on vulnerable code, fails at runtime after a minimal fix, measured
                       impact supports the claimed severity
  SEVERITY_MISMATCH    the exploit works but measured impact maps to a different severity
  DUPLICATE_BY_TRACE   the working exploit's fingerprint matches an earlier verified report's
  UNCONFIRMED          no accepted exploit within the budget; closest attempt and where it stalled
There is no "invalid": a human decides.

runs/<report_id>/ holds everything needed to re-check the verdict without any model call:
claim.json, report.md, verdict.json, poc.t.sol, fix.diff + fixed sources, raw forge outputs
(vuln-pass and fix-fail), every lane attempt, llm_calls.json with timings, fingerprint.json and
reproduce.sh.
"""

from __future__ import annotations

import asyncio
import json
import shutil
import time
from dataclasses import asdict, dataclass, field
from pathlib import Path

from . import fingerprint as fpm
from . import oracles
from .config import Config
from .events import bus
from .ingest import Claim
from .llm import CallRecord
from .swarm import SwarmOutcome


@dataclass
class Verdict:
    report_id: str
    verdict: str
    title: str
    claimed_severity: str
    measured_severity: str | None = None
    severity_rule: str | None = None
    measured_impact: str | None = None
    impacts: dict = field(default_factory=dict)
    conditions: list[str] = field(default_factory=list)
    duplicate_of: str | None = None
    duplicate_similarity: float | None = None
    nearest: tuple | None = None
    fix_locations: list[str] = field(default_factory=list)
    fix_root_cause: str | None = None
    vuln_pass: dict | None = None
    fix_fail: dict | None = None
    base_tests: dict | None = None
    winning_lane: str | None = None
    winning_round: int | None = None
    rounds_run: int = 0
    attempts: int = 0
    lanes: int = 0
    closest: dict | None = None
    rejected_candidates: list = field(default_factory=list)
    stop_reason: str = ""
    wall_s: float = 0.0
    tokens: int = 0
    llm: dict = field(default_factory=dict)
    contest_commit: str = ""
    harness: str = ""  # hash of the generated ExhibitHarness the evidence was produced with
    claim_match: dict | None = None  # the model check that the exploit proves the claimed flaw
    finished_at: float = 0.0


class DuplicateIndex:
    """Fingerprints of verified exploits in inbox order; earlier verified reports are canonicals."""

    def __init__(self, cfg: Config):
        c = cfg.cluster
        self.oc = fpm.OnlineClusterer(c.threshold, lambda a, b: fpm.similarity(a, b, c.w_fix, c.w_calls, c.w_storage))
        self.fps: dict[str, fpm.Fingerprint] = {}

    def add(self, fp: fpm.Fingerprint) -> fpm.Assignment:
        self.fps[fp.report_id] = fp
        return self.oc.add(fp)


def make_fingerprint(rid: str, out: SwarmOutcome, in_scope_vars: set[str], owner_only: set[str] | frozenset = frozenset()) -> fpm.Fingerprint:
    res = out.confirmed.result
    addrs = {a for n, a in res.addresses.items() if n in in_scope_vars}
    # owner-only calls (setNFTContractAddress, addWhitelistAddress, ...) are setup, not attack path
    calls = [c for c in res.call_path(addrs) if c.split(".")[-1] not in owner_only]
    storage = sorted({f"{c}.{v}" for c, v in res.sstores if c in in_scope_vars})
    return fpm.Fingerprint(rid, fpm.fix_on_path(out.fix.fix_locations, calls), calls, storage)


def _median(xs: list[float]) -> float | None:
    xs = sorted(xs)
    return xs[len(xs) // 2] if xs else None


def llm_summary(calls: list[CallRecord]) -> dict:
    if not calls:
        return {}
    tps = sorted(c.tokens_per_s for c in calls if c.tokens_per_s > 0)
    by_role: dict[str, int] = {}
    for c in calls:
        by_role[c.role] = by_role.get(c.role, 0) + 1
    return {
        "calls": len(calls),
        "by_role": by_role,
        "prompt_tokens": sum(c.prompt_tokens for c in calls),
        "completion_tokens": sum(c.completion_tokens for c in calls),
        "median_tokens_per_s": tps[len(tps) // 2] if tps else None,
        "p90_tokens_per_s": tps[int(len(tps) * 0.9)] if tps else None,
        "median_ttft_s": _median([c.ttft_s for c in calls if c.ttft_s is not None]),
        "models_served": sorted({c.model_served for c in calls if c.model_served}),
        "llm_wall_s_sum": round(sum(c.wall_s for c in calls), 2),
    }


def decide(claim: Claim, out: SwarmOutcome, dup: DuplicateIndex, in_scope_vars: set[str], calls: list[CallRecord],
           contest_commit: str, owner_only: set[str] | frozenset = frozenset()) -> tuple[Verdict, fpm.Fingerprint | None]:
    v = Verdict(claim.report_id, "UNCONFIRMED", claim.title, oracles.normalize_severity(claim.claimed_severity),
                rounds_run=out.rounds_run, attempts=out.attempts, lanes=len(out.lanes), stop_reason=out.stop_reason,
                wall_s=round(out.wall_s, 2), tokens=out.tokens, llm=llm_summary(calls), rejected_candidates=out.rejected_candidates,
                contest_commit=contest_commit, finished_at=time.time())
    if not out.confirmed:
        v.closest = out.closest
        return v, None
    res, fix = out.confirmed.result, out.fix
    m = oracles.measure(res)
    sev, rule = oracles.severity_of(m)
    v.measured_severity, v.severity_rule = sev, rule
    v.measured_impact, v.impacts, v.conditions = m.human(), res.impacts, m.conditions
    v.fix_locations, v.fix_root_cause = fix.fix_locations, fix.root_cause
    v.vuln_pass = {"status": res.status, "gas": res.gas, "impacts": res.impacts, "calls": [c.fn for c in res.calls if c.depth == 1]}
    v.fix_fail = fix.poc_on_fix
    v.base_tests = {"before": fix.base_tests_before, "after_fix": fix.base_tests_after}
    v.winning_lane, v.winning_round = out.confirmed.lane, out.confirmed.round
    # Oracle bar (also re-applied by `exhibit rescore` to recorded evidence): measured harm, and no
    # dependence on a trusted admin misbehaving.
    bar_fail = None
    if m.kind == "none":
        bar_fail = "no harness-measured impact under the current oracle" + (f" ({'; '.join(m.probes)})" if m.probes else "")
    elif "admin_action" in m.conditions:
        bar_fail = "exploit depends on a trusted admin action"
    if bar_fail:
        v.verdict = "UNCONFIRMED"
        v.closest = {"lane": out.confirmed.lane, "round": out.confirmed.round, "status": "pass", "score": out.confirmed.score,
                     "reason": f"test passes and fix-fail holds, but {bar_fail}", "stalled_at": f"oracle: {bar_fail}",
                     "code_path": str(out.confirmed.rel)}
        v.stop_reason = f"rejected by oracle: {bar_fail}"
        return v, None
    # Claim alignment: the exploit must be about the bug the report claims. Otherwise a lane that
    # wandered off and found some other real bug would "confirm" an unrelated (even invalid) report.
    aligned, why = claim_alignment(claim, fix.fix_locations, res)
    v.claim_match = fix.claim_match
    if aligned and fix.claim_match and fix.claim_match.get("same_bug") is False:
        aligned, why = False, "the exploit proves a different flaw: " + fix.claim_match.get("reason", "")
    if not aligned:
        v.verdict = "UNCONFIRMED"
        v.closest = {"lane": out.confirmed.lane, "round": out.confirmed.round, "status": "pass", "score": out.confirmed.score,
                     "reason": f"exploit works and is fix-fail verified, but it is not the claimed bug: {why}",
                     "stalled_at": f"claim alignment: {why}", "code_path": str(out.confirmed.rel)}
        v.rejected_candidates = out.rejected_candidates + [{"lane": out.confirmed.lane, "round": out.confirmed.round, "verdict": "misaligned",
                                                             "detail": why, "fix_locations": fix.fix_locations}]
        v.stop_reason = "exploit found but unrelated to the claim"
        # keep the measured facts on the card, but not as a confirmation of this report
        return v, None
    fp = make_fingerprint(claim.report_id, out, in_scope_vars, owner_only)
    a = dup.add(fp)
    v.nearest = a.runner_up if a.canonical == claim.report_id else (a.canonical, a.similarity)
    if a.canonical != claim.report_id:
        v.verdict, v.duplicate_of, v.duplicate_similarity = "DUPLICATE_BY_TRACE", a.canonical, a.similarity
    elif sev == v.claimed_severity:
        v.verdict = "CONFIRMED"
    else:
        v.verdict = "SEVERITY_MISMATCH"
    return v, fp


def claim_alignment(claim: Claim, fix_locations: list[str], res) -> tuple[bool, str]:
    """Does the verified exploit touch what the report talks about?

    claimed  = functions the extractor assigned to the claim + in-scope functions named in the text
    exploited = functions the fix changed + state-changing calls the test makes into in-scope code
    If the report names no in-scope function at all, a working exploit cannot be attributed to the
    claim (it must be some other bug), so the report is not confirmed and is sent to manual review."""
    claimed = {f.lower() for f in list(claim.target_functions) + list(claim.report_functions) if f}
    if not claimed:
        return False, "the report names no in-scope function, so a working exploit cannot be attributed to the claim"
    exploited = {loc.split(":")[-1].lower() for loc in fix_locations}
    exploited |= {c.fn.split(".")[-1].lower() for c in res.calls if c.depth == 1}
    exploited.discard("contract-level")
    if claimed & exploited:
        return True, "overlap: " + ", ".join(sorted(claimed & exploited))
    return False, f"report is about {sorted(claimed)[:6]}, exploit touches {sorted(exploited)[:6]}"


REPRODUCE = """#!/usr/bin/env bash
# Re-check this verdict without any model call: vuln-pass on the pinned code, fix-fail on the fixed copy.
# Needs the pinned contest checkout (commit in verdict.json); `exhibit prepare` creates it.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
exec "$root/.venv/bin/python" -m exhibit.cli reproduce "$here"
"""


def write_bundle(out_dir: Path, claim: Claim, report_path: Path, v: Verdict, out: SwarmOutcome,
                 fp: fpm.Fingerprint | None, calls: list[CallRecord]) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "claim.json").write_text(claim.model_dump_json(indent=1))
    shutil.copy2(report_path, out_dir / "report.md")
    (out_dir / "verdict.json").write_text(json.dumps(asdict(v), indent=1, default=str))
    (out_dir / "llm_calls.json").write_text(json.dumps([asdict(c) for c in calls], indent=1))
    (out_dir / "lanes.json").write_text(json.dumps([
        {"id": l.id, "parent": l.parent, "mutation": l.mutation, "hypothesis": l.hypothesis.model_dump(), "adapt_poc": l.adapt_poc,
         "alive": l.alive, "best": l.best, "tokens": l.tokens, "llm_s": round(l.llm_s, 2), "attempts": [asdict(a) for a in l.attempts]}
        for l in out.lanes], indent=1, default=str))
    if out.confirmed:
        c, fix = out.confirmed, out.fix
        (out_dir / "poc.t.sol").write_text(c.src)
        (out_dir / "poc_path.txt").write_text(c.rel + "\n")
        (out_dir / "fix.diff").write_text(fix.diff)
        fixed = out_dir / "fixed_src"
        for rel, text in fix.files.items():
            (fixed / rel).parent.mkdir(parents=True, exist_ok=True)
            (fixed / rel).write_text(text)
        (out_dir / "fix_check.json").write_text(json.dumps({k: v for k, v in fix.to_json().items() if k != "files"}, indent=1, default=str))
        ev = out_dir / "evidence"
        ev.mkdir(exist_ok=True)
        if c.result.raw_path and Path(c.result.raw_path).exists():
            shutil.copy2(c.result.raw_path, ev / "vuln_pass.forge.json")
        fix_raws = sorted((out_dir / "fix").rglob("*_onfix.forge.json"), key=lambda p: p.stat().st_mtime)
        if fix_raws:
            shutil.copy2(fix_raws[-1], ev / "fix_fail.forge.json")
        if fp:
            (out_dir / "fingerprint.json").write_text(json.dumps(fp.to_json(), indent=1))
    rs = out_dir / "reproduce.sh"
    rs.write_text(REPRODUCE)
    rs.chmod(0o755)
    bus.emit("verdict", report=claim.report_id, **{k: val for k, val in asdict(v).items() if k not in ("rejected_candidates",)},
             poc=(out.confirmed.src if out.confirmed else None), fix_diff=(out.fix.diff if out.fix and out.confirmed else None),
             fingerprint=(fp.to_json() if fp else None))


# Rescore: re-apply the current oracle to recorded evidence (no model calls, no forge runs)


def rescore(ids: list[str], runs_dir: Path, cfg: Config, abi, in_scope_vars: set[str], owner_only: set[str],
            contest_commit: str) -> dict[str, tuple[str, str]]:
    """For every bundle in inbox order: re-parse evidence/vuln_pass.forge.json with the current parser,
    re-measure, re-decide (oracle bar, alignment, severity, duplicates). The fix-fail result is
    recorded evidence and is reused as is. Returns {id: (old verdict, new verdict)}."""
    from . import runner
    from .ingest import Claim
    from .swarm import Candidate, SwarmOutcome

    dup = DuplicateIndex(cfg)
    changes: dict[str, tuple[str, str]] = {}
    for rid in sorted(ids, key=int):
        d = runs_dir / rid
        vp = d / "verdict.json"
        if not vp.exists():
            continue
        old = json.loads(vp.read_text())
        raw = d / "evidence" / "vuln_pass.forge.json"
        if not (d / "poc.t.sol").exists() or not raw.exists() or not (d / "fix_check.json").exists():
            changes[rid] = (old["verdict"], old["verdict"])
            continue
        claim = Claim.model_validate_json((d / "claim.json").read_text())
        res = runner.parse_test_json(raw.read_text(), old.get("winning_lane") or "poc", abi)
        fcj = json.loads((d / "fix_check.json").read_text())
        if res.status != "pass" or not fcj.get("accepted"):
            v = Verdict(**{k: old.get(k) for k in Verdict.__dataclass_fields__ if k in old})
            v.verdict, v.measured_severity, v.duplicate_of, v.duplicate_similarity = "UNCONFIRMED", None, None, None
            v.closest = {"lane": old.get("winning_lane"), "round": old.get("winning_round"), "status": res.status,
                         "reason": f"re-execution: vuln-pass {res.status} ({res.reason}), fix-fail {fcj.get('verdict')}",
                         "stalled_at": f"re-execution: {res.reason or fcj.get('detail', '')}"}
            v.stop_reason = "recorded PoC no longer verifies under the current harness"
            vp.write_text(json.dumps(asdict(v), indent=1, default=str))
            (d / "fingerprint.json").unlink(missing_ok=True)
            changes[rid] = (old["verdict"], "UNCONFIRMED")
            continue
        fix = oracles.FixCheck(**{k: fcj.get(k) for k in ("accepted", "verdict", "diff", "fix_locations", "root_cause",
                                                            "poc_on_fix", "base_tests_before", "base_tests_after", "detail",
                                                            "claim_match")})
        cand = Candidate(old.get("winning_lane") or "poc", old.get("winning_round") or 0,
                         (d / "poc_path.txt").read_text().strip() if (d / "poc_path.txt").exists() else "", (d / "poc.t.sol").read_text(), res, 0.0)
        out = SwarmOutcome(cand, fix, [None] * int(old.get("lanes") or 0), old.get("rounds_run") or 0, old.get("attempts") or 0,
                           None, old.get("rejected_candidates") or [], old.get("stop_reason") or "", old.get("wall_s") or 0.0, old.get("tokens") or 0)
        calls = []
        v, fp = decide(claim, out, dup, in_scope_vars, calls, contest_commit, owner_only)
        v.llm, v.wall_s, v.tokens, v.finished_at = old.get("llm") or {}, old.get("wall_s"), old.get("tokens"), old.get("finished_at")
        v.harness = old.get("harness") or ""
        vp.write_text(json.dumps(asdict(v), indent=1, default=str))
        if fp:
            (d / "fingerprint.json").write_text(json.dumps(fp.to_json(), indent=1))
        elif (d / "fingerprint.json").exists():
            (d / "fingerprint.json").unlink()
        changes[rid] = (old["verdict"] + (f"/{old.get('measured_severity')}" if old.get("measured_severity") else ""),
                        v.verdict + (f"/{v.measured_severity}" if v.measured_severity else ""))
    return changes


async def match_claims(ids: list[str], runs_dir: Path, llm, concurrency: int = 8) -> dict[str, dict]:
    """Run the claim-match check on recorded bundles whose accepted fix has none yet (runs recorded
    before the check existed). One model call per bundle; the result is stored in fix_check.json and
    applied by rescore. A live run rejects the candidate and keeps searching; a rescore can only
    turn the verdict UNCONFIRMED. Returns {id: claim_match}."""
    from .ingest import Claim

    sem = asyncio.Semaphore(concurrency)

    async def one(rid: str) -> tuple[str, dict] | None:
        d = runs_dir / rid
        fp, vp = d / "fix_check.json", d / "verdict.json"
        if not fp.exists() or not vp.exists():
            return None
        fcj, old = json.loads(fp.read_text()), json.loads(vp.read_text())
        if not fcj.get("accepted") or fcj.get("claim_match"):
            return None
        claim = Claim.model_validate_json((d / "claim.json").read_text())
        calls = (old.get("vuln_pass") or {}).get("calls") or []
        async with sem:
            try:
                m = await oracles.match_claim(llm, claim, fcj.get("root_cause") or "", fcj.get("diff") or "", calls,
                                              old.get("measured_impact") or "")
            except Exception as e:  # left without a result, so the next --match-claims retries it
                return rid, {"same_bug": None, "reason": f"check failed: {str(e)[:200]}"}
        fcj["claim_match"] = m.model_dump()
        fp.write_text(json.dumps(fcj, indent=1, default=str))
        return rid, fcj["claim_match"]

    done = await asyncio.gather(*(one(r) for r in sorted(ids, key=int)))
    return dict(x for x in done if x)


async def reexecute(ids: list[str], runs_dir: Path, base: Path, lib: Path, abi, base_test_path: str,
                    test_timeout_s: float = 60, mem_mb: int = 8192) -> dict[str, str]:
    """Re-run every bundle's recorded PoC under the CURRENT harness (vuln-pass) and against the
    recorded fixed source (fix-fail). No model calls. Overwrites the evidence and fix_check.json (the
    earlier versions are in git history). Returns {id: short status}."""
    from . import runner, sandbox

    bundles = {}
    for rid in sorted(ids, key=int):
        d = runs_dir / rid
        if (d / "poc.t.sol").exists() and (d / "poc_path.txt").exists() and (d / "fixed_src").exists():
            bundles[rid] = ((d / "poc_path.txt").read_text().strip(), (d / "poc.t.sol").read_text())
    status: dict[str, str] = {}
    if not bundles:
        return status
    work = runs_dir / "_reexecute"
    shutil.rmtree(work, ignore_errors=True)
    ws = sandbox.clone_workspace(base, work / "ws")
    comp = await runner.compile_batch(ws, lib, {rel: src for rel, src in bundles.values()}, timeout_s=600, mem_mb=mem_mb)
    ws_of = {rel: ws for rel in comp.compiled}
    if comp.via_ir:
        wsv = sandbox.clone_workspace(base, work / "ws-viair")
        with (wsv / "foundry.toml").open("a") as f:
            f.write("\nvia_ir = true\n")
        ok, _, _ = await runner.compile_via_ir(wsv, lib, {rel: src for rel, src in bundles.values() if rel in comp.via_ir}, timeout_s=1200, mem_mb=mem_mb)
        ws_of.update({rel: wsv for rel in ok})
    baseline = await oracles.base_suite(base, lib, base_test_path, work, test_timeout_s, mem_mb)
    for rid, (rel, src) in bundles.items():
        d = runs_dir / rid
        if rel not in ws_of:
            status[rid] = "poc no longer compiles: " + (comp.errors.get(rel) or "")[:200]
            continue
        raw_dir = work / "raw" / rid
        r = await runner.run_lane(ws_of[rel], lib, rel, "reexec", abi, work, timeout_s=test_timeout_s, mem_mb=mem_mb, raw_dir=raw_dir)
        ev = d / "evidence"
        ev.mkdir(exist_ok=True)
        shutil.copy2(raw_dir / "reexec.forge.json", ev / "vuln_pass.forge.json")
        fixed = {str(p.relative_to(d / "fixed_src")): p.read_text() for p in (d / "fixed_src").rglob("*") if p.is_file()}
        fc = await oracles.check_fix(base, lib, work / f"fix-{rid}", rel, src, fixed, abi, base_test_path=base_test_path,
                                     baseline=baseline, timeout_s=600, test_timeout_s=test_timeout_s, mem_mb=mem_mb,
                                     raw_dir=work / "rawfix" / rid)
        old = json.loads((d / "fix_check.json").read_text()) if (d / "fix_check.json").exists() else {}
        merged = old | {k: v for k, v in fc.to_json().items() if k in ("accepted", "verdict", "poc_on_fix", "base_tests_before", "base_tests_after", "detail")}
        (d / "fix_check.json").write_text(json.dumps(merged, indent=1, default=str))
        fixraw = next((work / "rawfix" / rid).glob("*.forge.json"), None)
        if fixraw:
            shutil.copy2(fixraw, ev / "fix_fail.forge.json")
        status[rid] = f"vuln-pass {r.status}, fix-fail {fc.verdict}"
        shutil.rmtree(work / f"fix-{rid}", ignore_errors=True)
    shutil.rmtree(work, ignore_errors=True)
    return status
