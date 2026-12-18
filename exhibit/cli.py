"""exhibit command line."""

from __future__ import annotations

import argparse
import asyncio
import json
import shutil
import sys
from pathlib import Path

from .config import RUNS_DIR, load


def _cfg(args):
    cfg = load()
    if getattr(args, "lanes", None):
        cfg.swarm.lanes = args.lanes
    if getattr(args, "rounds", None):
        cfg.swarm.rounds = args.rounds
    if getattr(args, "report_concurrency", None):
        cfg.swarm.report_concurrency = args.report_concurrency
    if getattr(args, "token_budget", None):
        cfg.swarm.token_budget = args.token_budget
    if getattr(args, "model", None):
        cfg.llm.model = args.model
    if not 1 <= cfg.swarm.lanes <= 64:
        raise SystemExit("--lanes must be between 1 and 64")
    return cfg


def cmd_prepare(args):
    from . import contests, env, groundtruth
    c = contests.get(args.contest)
    base = asyncio.run(env.prepare_base(c, force=args.force))
    gt = groundtruth.build(c.name)
    pack = env.context_pack(c, base)
    print(f"base build: {base}\nbase test: {pack.base_test.path}::{pack.base_test.contract}")
    print("found-by cross-check:")
    for x in gt["found_by_check"]:
        print(f"  {x['issue']} #{x['source']}: found_by={x['found_by']} derived={x['derived_members']} {x['by_tier']}")


def cmd_probe(args):
    from .llm import LLMAuthError, probe
    try:
        print(json.dumps(asyncio.run(probe(_cfg(args).llm)), indent=1))
    except LLMAuthError as e:
        print(f"KEY REFUSED: HTTP {e.status}\n{e.body}", file=sys.stderr)
        sys.exit(2)


def cmd_run(args):
    from .llm import LLMAuthError
    from .pipeline import run_set
    cfg = _cfg(args)
    ids = args.ids.split(",") if args.ids else None

    async def go():
        if args.serve:
            from .server import serve_background
            await serve_background(args.port)
        return await run_set(args.contest, args.set, cfg, ids, resume=args.resume)

    try:
        r = asyncio.run(go())
    except LLMAuthError as e:
        what = "usage cap reached" if e.status == 429 else "the model endpoint refused the key"
        print(f"\nSTOPPED: {what} (HTTP {e.status}). No fallback provider is used. Finished reports are kept;"
              f" rerun with --resume to continue.\n{e.body}", file=sys.stderr)
        sys.exit(2)
    print((RUNS_DIR / "eval.md").read_text())
    print(f"verdicts: {r['verdict_counts']}  ->  {RUNS_DIR / 'eval.md'}")


def cmd_eval(args):
    from . import eval as ev
    from .pipeline import resolve_ids
    ids = resolve_ids(args.contest, args.set, args.ids.split(",") if args.ids else None)
    meta = json.loads((RUNS_DIR / "run.json").read_text()) if (RUNS_DIR / "run.json").exists() else {}
    ev.evaluate(args.contest, ids, load(), RUNS_DIR, meta)
    print((RUNS_DIR / "eval.md").read_text())


def cmd_serve(args):
    from .server import serve
    serve(args.port, replay_path=args.replay, speed=args.speed, results=args.results)


def cmd_reproduce(args):
    """Re-run vuln-pass and fix-fail from an evidence bundle alone (no model calls)."""
    from . import env, oracles, reproduce
    d = Path(args.bundle)
    v = json.loads((d / "verdict.json").read_text())
    if not (d / "poc.t.sol").exists():
        print(f"{v['report_id']}: {v['verdict']}; no PoC to reproduce (closest attempt: {json.dumps(v.get('closest'), default=str)[:400]})")
        return

    async def go():
        project = await reproduce.load_project(args.contest)
        vuln = await reproduce.run_poc(project, d, "vulnerable")
        rel = (d / "poc_path.txt").read_text().strip()
        pack = env.context_pack(project.contest, project.base)
        tmp = d / "work-reproduce"
        baseline = await oracles.base_suite(project.base, project.lib, pack.base_test.path, tmp, 60, 4096)
        fc = await oracles.check_fix(project.base, project.lib, tmp / "fix", rel, (d / "poc.t.sol").read_text(),
                                     reproduce.fixed_sources(d), project.abi, base_test_path=pack.base_test.path,
                                     baseline=baseline, timeout_s=300, test_timeout_s=60, mem_mb=8192)
        shutil.rmtree(tmp, ignore_errors=True)
        print(f"report {v['report_id']} recorded verdict: {v['verdict']}")
        print(f"vuln-pass: {vuln['status']} impacts={vuln['impacts']}")
        print(f"fix-fail : {fc.verdict} ({fc.detail[:200]})")
        ok = vuln["status"] == "pass" and fc.accepted
        print("REPRODUCED" if ok else "NOT REPRODUCED")
        if not ok:
            sys.exit(1)

    asyncio.run(go())


def cmd_rescore(args):
    """Re-apply the current oracle to recorded evidence. No forge runs unless --reexecute, no model calls
    unless --match-claims."""
    from . import contests, env, oracles, runner
    from . import eval as ev
    from .pipeline import resolve_ids
    from .verdict import rescore
    c = contests.get(args.contest)
    base = asyncio.run(env.prepare_base(c))
    pack = env.context_pack(c, base)
    abi = runner.AbiIndex.build(base / "out", [Path(p).stem for p in c.in_scope], {p: (base / p).read_text() for p in c.in_scope})
    in_scope_types = {Path(p).stem for p in c.in_scope}
    in_scope_vars = {n for t, n in env.contract_vars(pack.base_test) if t in in_scope_types}
    oracles.PROTOCOL_VARS = in_scope_vars
    ids = resolve_ids(args.contest, args.set, args.ids.split(",") if args.ids else None)
    if args.reexecute:
        from .verdict import reexecute
        st = asyncio.run(reexecute(ids, RUNS_DIR, base, env.lib_dir(c), abi, pack.base_test.path))
        for rid, msg in st.items():
            print(f"re-executed {rid:>4}: {msg}")
        harness = json.loads((base / ".exhibit-built").read_text()).get("harness", "")
        for rid in st:
            vp = RUNS_DIR / rid / "verdict.json"
            if vp.exists():
                v = json.loads(vp.read_text())
                v["harness"] = harness
                vp.write_text(json.dumps(v, indent=1, default=str))
    if args.match_claims:
        from .llm import LLM
        from .verdict import match_claims

        async def run_matches():
            llm = LLM(load().llm)
            try:
                return await match_claims(ids, RUNS_DIR, llm)
            finally:
                print(f"claim match: {len(llm.calls)} calls, ${sum(c.cost_usd or 0 for c in llm.calls):.3f} provider-reported")
                await llm.aclose()
        for rid, m in asyncio.run(run_matches()).items():
            label = {True: "same", False: "DIFFERENT", None: "not checked"}[m["same_bug"]]
            print(f"claim match {rid:>4}: {label}: {m['reason'][:150]}")
    changes = rescore(ids, RUNS_DIR, load(), abi, in_scope_vars, abi.owner_only, c.code_commit)
    for rid, (a, b) in changes.items():
        print(f"{rid:>4}  {a:<28} -> {b}{'' if a == b else '   *'}")
    meta = json.loads((RUNS_DIR / "run.json").read_text()) if (RUNS_DIR / "run.json").exists() else {}
    ev.evaluate(args.contest, ids, load(), RUNS_DIR, meta | {"rescored": True})


def cmd_groundtruth(args):
    from . import groundtruth
    r = groundtruth.build(args.contest, refresh=args.refresh)
    print(json.dumps(r["found_by_check"], indent=1))


def main(argv=None):
    p = argparse.ArgumentParser(prog="exhibit", description="Exhibit A: executed-evidence triage for vulnerability reports")
    sub = p.add_subparsers(dest="cmd", required=True)

    def common(sp):
        sp.add_argument("--contest", default="crestal")

    sp = sub.add_parser("prepare", help="checkout, hardened base build, ground truth")
    common(sp)
    sp.add_argument("--force", action="store_true")
    sp.set_defaults(fn=cmd_prepare)

    sp = sub.add_parser("probe", help="check the model key and show which model Nexus Auto serves")
    sp.add_argument("--model")
    sp.set_defaults(fn=cmd_probe)

    sp = sub.add_parser("run", help="triage a set of reports")
    common(sp)
    sp.add_argument("--set", default="default", help="default | smoke | canonical | all")
    sp.add_argument("--ids", help="comma-separated report ids (overrides --set)")
    sp.add_argument("--lanes", type=int)
    sp.add_argument("--rounds", type=int)
    sp.add_argument("--report-concurrency", type=int)
    sp.add_argument("--token-budget", type=int)
    sp.add_argument("--model")
    sp.add_argument("--serve", action="store_true", help="also serve the live board")
    sp.add_argument("--resume", action="store_true", help="keep finished verdicts, run only the rest")
    sp.add_argument("--port", type=int, default=8000)
    sp.set_defaults(fn=cmd_run)

    sp = sub.add_parser("eval", help="recompute runs/eval.{json,md} from runs/")
    common(sp)
    sp.add_argument("--set", default="default")
    sp.add_argument("--ids")
    sp.set_defaults(fn=cmd_eval)

    sp = sub.add_parser("serve", help="live board (or replay a recorded run)")
    sp.add_argument("--port", type=int, default=8000)
    sp.add_argument("--replay", help="events.jsonl to replay")
    sp.add_argument("--speed", type=float, default=1.0, help="replay speed multiplier")
    sp.add_argument("--results", action="store_true", help="show finished verdicts from runs/ (no model calls)")
    sp.set_defaults(fn=cmd_serve)

    sp = sub.add_parser("reproduce", help="re-check a verdict from runs/<id>/ without model calls")
    common(sp)
    sp.add_argument("bundle")
    sp.set_defaults(fn=cmd_reproduce)

    sp = sub.add_parser("rescore", help="re-apply the current oracle to recorded evidence (no model calls unless --match-claims)")
    common(sp)
    sp.add_argument("--reexecute", action="store_true", help="re-run recorded PoCs and fix-fail under the current harness first")
    sp.add_argument("--match-claims", action="store_true",
                    help="run the claim-match model check on bundles recorded without it (one call per verified exploit)")
    sp.add_argument("--set", default="default")
    sp.add_argument("--ids")
    sp.set_defaults(fn=cmd_rescore)

    sp = sub.add_parser("groundtruth", help="rebuild ground truth from GitHub")
    common(sp)
    sp.add_argument("--refresh", action="store_true")
    sp.set_defaults(fn=cmd_groundtruth)

    args = p.parse_args(argv)
    args.fn(args)


if __name__ == "__main__":
    main()
