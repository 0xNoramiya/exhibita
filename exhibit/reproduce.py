"""Run an evidence bundle's PoC again in the sandbox, against the pinned code or the recorded fix.

No model calls: everything comes from runs/<id>/ (poc.t.sol, poc_path.txt, fixed_src/).
Used by `exhibit reproduce` and by the board's fix switch.
"""

from __future__ import annotations

import json
import shutil
import time
from dataclasses import dataclass
from pathlib import Path

from . import contests, env, runner, sandbox


@dataclass
class Project:
    contest: contests.Contest
    base: Path
    lib: Path
    abi: runner.AbiIndex


async def load_project(contest_name: str) -> Project:
    c = contests.get(contest_name)
    base = await env.prepare_base(c)
    abi = runner.AbiIndex.build(base / "out", [Path(p).stem for p in c.in_scope], {p: (base / p).read_text() for p in c.in_scope})
    return Project(c, base, env.lib_dir(c), abi)


def fixed_sources(bundle: Path) -> dict[str, str]:
    root = bundle / "fixed_src"
    return {str(p.relative_to(root)): p.read_text() for p in root.rglob("*") if p.is_file()}


async def run_poc(project: Project, bundle: Path, code: str, *, timeout_s: float = 300, test_timeout_s: float = 60,
                  mem_mb: int = 8192) -> dict:
    """code is "vulnerable" (the pinned commit) or "fixed" (the recorded minimal fix applied).
    Returns the forge outcome of the PoC: status pass | fail | compile_error | timeout, the revert
    reason, and the impact the harness measured."""
    if code not in ("vulnerable", "fixed"):
        raise ValueError(f"code must be 'vulnerable' or 'fixed', not {code!r}")
    v = json.loads((bundle / "verdict.json").read_text())
    if v["contest_commit"] != project.contest.code_commit:
        raise ValueError(f"bundle was produced at {v['contest_commit']}, registry pins {project.contest.code_commit}")
    rel = (bundle / "poc_path.txt").read_text().strip()
    src = (bundle / "poc.t.sol").read_text()
    work = bundle / "work-reproduce" / code
    shutil.rmtree(work, ignore_errors=True)
    t0 = time.monotonic()
    try:
        ws = sandbox.clone_workspace(project.base, work / "ws")
        if code == "vulnerable":
            comp = await runner.compile_batch(ws, project.lib, {rel: src}, timeout_s=timeout_s, mem_mb=mem_mb)
            if rel not in comp.compiled:
                return {"code": code, "status": "compile_error", "reason": (comp.errors.get(rel) or "")[:600], "impacts": {},
                        "seconds": round(time.monotonic() - t0, 1)}
        else:
            for path, text in fixed_sources(bundle).items():
                (ws / path).write_text(text)
            (ws / rel).write_text(src)
            build = await sandbox.forge(ws, project.lib, ["build", "--offline"], writable_project=True, timeout_s=timeout_s, mem_mb=mem_mb)
            if not build.ok:
                return {"code": code, "status": "compile_error", "reason": (build.stdout + build.stderr)[-600:], "impacts": {},
                        "seconds": round(time.monotonic() - t0, 1)}
        r = await runner.run_lane(ws, project.lib, rel, f"switch_{code}", project.abi, work, timeout_s=test_timeout_s, mem_mb=mem_mb)
        measured = {k.split(":", 1)[1]: val for k, val in r.impacts.items() if k.startswith("exhibit_measured:") and val}
        return {"code": code, "status": r.status, "reason": r.reason, "impacts": measured, "seconds": round(time.monotonic() - t0, 1)}
    finally:
        shutil.rmtree(work, ignore_errors=True)
