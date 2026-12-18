"""Run a set of reports end to end: ingest -> swarm -> oracles -> verdict -> evidence -> eval."""

from __future__ import annotations

import asyncio
import json
import shutil
import subprocess
import time
import traceback
from pathlib import Path

from . import contests, env, groundtruth, ingest, runner
from . import eval as evaluation
from .config import RUNS_DIR, Config
from .events import bus
from .llm import LLM, LLMAuthError, current_report
from .swarm import Swarm, SwarmOutcome
from .verdict import DuplicateIndex, decide, write_bundle


def resolve_ids(contest: str, set_name: str, ids: list[str] | None) -> list[str]:
    if ids:
        return [str(int(i)) for i in ids]
    if set_name == "all":
        return sorted(groundtruth.load(contest)["reports"], key=int)
    sets = groundtruth.EVAL_SETS.get(contest, {})
    if set_name not in sets:
        raise SystemExit(f"unknown set {set_name!r}; known: {', '.join(sets)} or all")
    return [str(i) for i in sets[set_name]]


def report_path(contest: contests.Contest, rid: str) -> Path:
    return groundtruth.report_file(contest.name, rid)


def finished(runs_dir: Path, rid: str) -> bool:
    """A report is finished when it has a verdict that was not cut short by an infrastructure stop."""
    p = runs_dir / rid / "verdict.json"
    if not p.exists():
        return False
    v = json.loads(p.read_text())
    return not str(v.get("stop_reason", "")).startswith(("error:", "stopped:"))


def exhibit_commit() -> str:
    """This repo's HEAD, with "+dirty" when tracked files differ: "commit" in run meta is the contest's."""
    root = Path(__file__).resolve().parent.parent
    git = ["git", "-C", str(root)]
    head = subprocess.run([*git, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run([*git, "diff", "--quiet", "HEAD", "--", "exhibit"]).returncode != 0
    return (head or "unknown") + ("+dirty" if dirty else "")


async def run_set(contest_name: str, set_name: str, cfg: Config, ids: list[str] | None = None,
                  runs_dir: Path = RUNS_DIR, resume: bool = False) -> dict:
    c = contests.get(contest_name)
    ids = resolve_ids(contest_name, set_name, ids)
    runs_dir.mkdir(parents=True, exist_ok=True)
    ev_path = runs_dir / "events.jsonl"
    if ev_path.exists() and not resume:
        ev_path.rename(runs_dir / f"events.{int(time.time())}.jsonl.bak")
    if resume and ev_path.exists():
        # replay the earlier part of the run into the in-memory history so the board shows it
        for line in ev_path.read_text().splitlines():
            if line.strip():
                bus.history.append(json.loads(line))
    bus.add_sink(ev_path)

    base = await env.prepare_base(c)
    lib = env.lib_dir(c)
    pack = env.context_pack(c, base)
    abi = runner.AbiIndex.build(base / "out", [Path(p).stem for p in c.in_scope], {p: (base / p).read_text() for p in c.in_scope})
    gt = groundtruth.load(c.name)["reports"]
    known_fns = {s.split(".")[1].split("(")[0] for s in pack.signatures} | set(env.all_function_names(base, list(c.in_scope)))
    in_scope_types = {Path(p).stem for p in c.in_scope}
    in_scope_vars = {n for t, n in env.contract_vars(pack.base_test) if t in in_scope_types}
    from . import oracles
    oracles.PROTOCOL_VARS = in_scope_vars

    harness_hash = json.loads((base / ".exhibit-built").read_text()).get("harness", "")
    llm = LLM(cfg.llm)
    meta = {"contest": c.name, "set": set_name, "ids": ids, "lanes": cfg.swarm.lanes, "rounds": cfg.swarm.rounds,
            "model": cfg.llm.model, "base_url": cfg.llm.base_url, "started_at": time.time(), "commit": c.code_commit,
            "exhibit_commit": exhibit_commit()}
    bus.emit("run_start", **meta)
    for rid in ids:
        meta_r = gt.get(rid, {})
        bus.emit("inbox", report=rid, title=meta_r.get("title"), claimed_severity=meta_r.get("claimed_severity"),
                 pseudonym=meta_r.get("pseudonym"), truth={k: meta_r.get(k) for k in ("status", "family", "final_severity", "tier")})

    dup = DuplicateIndex(cfg)
    forge_sem = asyncio.Semaphore(cfg.swarm.forge_concurrency)
    rep_sem = asyncio.Semaphore(cfg.swarm.report_concurrency)
    decided = {rid: asyncio.Event() for rid in ids}
    order = sorted(ids, key=int)
    t_run = time.monotonic()
    done_already: set[str] = set()
    if resume:
        from . import fingerprint as fpm
        for rid in order:
            if finished(runs_dir, rid):
                done_already.add(rid)
                fpp = runs_dir / rid / "fingerprint.json"
                if fpp.exists():
                    dup.add(fpm.Fingerprint(**json.loads(fpp.read_text())))
                decided[rid].set()
        bus.emit("resume", skipped=sorted(done_already, key=int))

    async def one(rid: str):
        if rid in done_already:
            return None
        async with rep_sem:
            current_report.set(rid)
            out_dir = runs_dir / rid
            if out_dir.exists():
                shutil.rmtree(out_dir)
            out_dir.mkdir(parents=True)
            t0 = time.monotonic()
            bus.emit("report_start", report=rid)
            outcome: SwarmOutcome | None = None
            sw = None
            claim = None
            try:
                rp = report_path(c, rid)
                parsed = ingest.parse_report(rp, known_fns, in_scope_types)
                try:
                    claim = await ingest.extract_claim(llm, parsed, known_fns)
                except LLMAuthError:
                    raise
                except Exception as e:  # extraction is an enhancement; the deterministic claim still works
                    bus.emit("swarm_note", report=rid, note=f"LLM extraction failed ({str(e)[:200]}); using deterministic claim")
                    claim = ingest.claim_offline(parsed)
                (out_dir / "claim.json").write_text(claim.model_dump_json(indent=1))
                bus.emit("claim", report=rid, claim=json.loads(claim.model_dump_json()))
                sw = Swarm(llm=llm, cfg=cfg, claim=claim, pack=pack, base=base, lib=lib, abi=abi, out_dir=out_dir, forge_sem=forge_sem)
                outcome = await sw.run()
            except LLMAuthError:
                raise
            except Exception as e:
                tb = traceback.format_exc()
                (out_dir / "error.txt").write_text(tb)
                bus.emit("report_error", report=rid, error=str(e)[:500])
                claim = claim or ingest.claim_offline(ingest.parse_report(report_path(c, rid)))
                outcome = SwarmOutcome(None, None, sw.lanes if sw else [], 0, 0, None, [], f"error: {e}", time.monotonic() - t0,
                                       sw.tokens_used() if sw else 0)
            t_done = time.monotonic()  # this report's own work ends here; the wait below is only ordering
            # decide in inbox order so "earlier" is well defined for DUPLICATE_BY_TRACE
            earlier = [decided[x] for x in order[: order.index(rid)]]
            await asyncio.gather(*(e.wait() for e in earlier))
            calls = [cr for cr in llm.calls if cr.report == rid]
            v, fp = decide(claim, outcome, dup, in_scope_vars, calls, c.code_commit, abi.owner_only)
            v.wall_s = round(t_done - t0, 2)
            v.harness = harness_hash
            write_bundle(out_dir, claim, report_path(c, rid), v, outcome, fp, calls)
            decided[rid].set()
            if sw:
                sw.cleanup()
            return v

    try:
        await asyncio.gather(*[one(r) for r in order])
    finally:
        await llm.aclose()
    meta["wall_s"] = round(time.monotonic() - t_run, 1)
    (runs_dir / "run.json").write_text(json.dumps(meta, indent=1))
    result = evaluation.evaluate(c.name, ids, cfg, runs_dir, meta)
    bus.emit("run_done", wall_s=meta["wall_s"], eval={k: result[k] for k in ("verdict_counts", "recall_valid_strict", "recall_valid_exploit_verified",
                                                                           "false_confirmation", "severity_agreement")},
             clustering={"trace": result["clustering"]["trace"], "text": result["clustering"]["text_tfidf"]["common_subset"]},
             speed=result["speed"])
    return result
