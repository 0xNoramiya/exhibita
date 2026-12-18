"""API + SSE stream for the live board.

GET /            the board (ui/index.html)
GET /events      Server-Sent Events: full history first, then live events
GET /api/eval    runs/eval.json
GET /runs/...    evidence bundles (read-only static files)
POST /api/run/{rid}/{code}  run the bundle's PoC in the sandbox on "vulnerable" or "fixed" code (fix switch)
Replay mode re-emits a recorded runs/events.jsonl with its original timing (optionally sped up).
"""

from __future__ import annotations

import asyncio
import json
import time
from pathlib import Path

import uvicorn
from starlette.applications import Starlette
from starlette.responses import FileResponse, JSONResponse, StreamingResponse
from starlette.routing import Mount, Route
from starlette.staticfiles import StaticFiles

from . import reproduce
from .config import ROOT, RUNS_DIR
from .events import bus

UI_DIR = ROOT / "ui"
CONTEST = "crestal"

# Fix switch: one sandboxed forge run at a time, each result kept for the life of the server.
_switch_lock = asyncio.Lock()
_switch_results: dict[tuple[str, str], dict] = {}
_project: reproduce.Project | None = None


async def index(request):
    return FileResponse(UI_DIR / "index.html")


async def events(request):
    q = bus.subscribe()
    history = list(bus.history)

    async def gen():
        try:
            yield "retry: 2000\n\n"
            for e in history:
                yield f"data: {json.dumps(e, default=str)}\n\n"
            yield 'data: {"type": "history_end"}\n\n'
            while True:
                if await request.is_disconnected():
                    break
                try:
                    e = await asyncio.wait_for(q.get(), timeout=15)
                    yield f"data: {json.dumps(e, default=str)}\n\n"
                except asyncio.TimeoutError:
                    yield ": keepalive\n\n"
        finally:
            bus.unsubscribe(q)

    return StreamingResponse(gen(), media_type="text/event-stream", headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"})


async def api_eval(request):
    p = RUNS_DIR / "eval.json"
    return JSONResponse(json.loads(p.read_text())) if p.exists() else JSONResponse({}, status_code=404)


async def api_calls(request):
    rid = request.path_params["rid"]
    p = RUNS_DIR / rid / "llm_calls.json"
    return JSONResponse(json.loads(p.read_text())) if p.exists() else JSONResponse([], status_code=404)


async def api_run(request):
    global _project
    rid, code = request.path_params["rid"], request.path_params["code"]
    bundle = RUNS_DIR / rid
    if not rid.isdigit() or code not in ("vulnerable", "fixed") or not (bundle / "poc.t.sol").exists():
        return JSONResponse({"error": f"no PoC to run for #{rid} on {code} code"}, status_code=404)
    async with _switch_lock:
        if (rid, code) not in _switch_results:
            if _project is None:
                _project = await reproduce.load_project(CONTEST)
            try:
                res = await reproduce.run_poc(_project, bundle, code)
            except ValueError as e:
                return JSONResponse({"error": str(e)}, status_code=409)
            _switch_results[(rid, code)] = res | {"ran_at": time.time()}
    return JSONResponse(_switch_results[(rid, code)])


def make_app() -> Starlette:
    RUNS_DIR.mkdir(parents=True, exist_ok=True)
    return Starlette(routes=[
        Route("/", index),
        Route("/events", events),
        Route("/api/eval", api_eval),
        Route("/api/calls/{rid}", api_calls),
        Route("/api/run/{rid}/{code}", api_run, methods=["POST"]),
        Mount("/ui", StaticFiles(directory=UI_DIR)),
        Mount("/runs", StaticFiles(directory=RUNS_DIR)),
    ])


async def replay(path: Path, speed: float = 1.0) -> None:
    """Re-emit a recorded run with its original inter-event timing (divided by speed)."""
    lines = [json.loads(l) for l in path.read_text().splitlines() if l.strip()]
    if not lines:
        return
    bus.emit("replay_start", source=str(path), speed=speed, events=len(lines))
    prev = lines[0]["ts"]
    for e in lines:
        gap = max(0.0, (e["ts"] - prev) / speed)
        prev = e["ts"]
        if gap:
            await asyncio.sleep(min(gap, 5.0))
        e = dict(e)
        t = e.pop("type")
        e.pop("ts", None)
        bus.emit(t, replayed=True, **e)
    bus.emit("replay_done")


def load_results(contest: str = "crestal", ids: list[str] | None = None) -> None:
    """Populate the event history from finished evidence bundles (no model calls): inbox, claims,
    verdict cards with PoC / fix diff / fingerprint, and the eval. Used by `exhibit serve --results`."""
    from . import groundtruth
    gt = groundtruth.load(contest)["reports"]
    if ids is None:
        ids = sorted((p.parent.name for p in RUNS_DIR.glob("*/verdict.json")), key=int)
    bus.emit("run_start", contest=contest, ids=ids, mode="results")
    for rid in ids:
        t = gt.get(rid, {})
        bus.emit("inbox", report=rid, title=t.get("title"), claimed_severity=t.get("claimed_severity"), pseudonym=t.get("pseudonym"),
                 truth={k: t.get(k) for k in ("status", "family", "final_severity", "tier")})
    for rid in ids:
        d = RUNS_DIR / rid
        v = json.loads((d / "verdict.json").read_text())
        if (d / "claim.json").exists():
            bus.emit("claim", report=rid, claim=json.loads((d / "claim.json").read_text()))
        for c in json.loads((d / "llm_calls.json").read_text()) if (d / "llm_calls.json").exists() else []:
            bus.emit("llm_call", **{k: val for k, val in c.items() if k != "stream_marks"}, replayed=True)
        poc = (d / "poc.t.sol").read_text() if (d / "poc.t.sol").exists() and v["verdict"] != "UNCONFIRMED" else None
        diff = (d / "fix.diff").read_text() if (d / "fix.diff").exists() and v["verdict"] != "UNCONFIRMED" else None
        fp = json.loads((d / "fingerprint.json").read_text()) if (d / "fingerprint.json").exists() else None
        bus.emit("verdict", **{k: val for k, val in v.items() if k != "rejected_candidates"}, report=rid, poc=poc, fix_diff=diff, fingerprint=fp)
    ev = RUNS_DIR / "eval.json"
    if ev.exists():
        e = json.loads(ev.read_text())
        bus.emit("run_done", wall_s=e.get("run", {}).get("wall_s"), eval={k: e[k] for k in ("verdict_counts", "recall_valid_strict",
                 "recall_valid_exploit_verified", "false_confirmation", "severity_agreement")}, speed=e["speed"])


async def serve_background(port: int) -> asyncio.Task:
    server = uvicorn.Server(uvicorn.Config(make_app(), host="127.0.0.1", port=port, log_level="warning"))
    task = asyncio.create_task(server.serve())
    print(f"live board: http://127.0.0.1:{port}/")
    return task


def serve(port: int = 8000, replay_path: str | None = None, speed: float = 1.0, results: bool = False) -> None:
    if results:
        load_results()

    async def main():
        server = uvicorn.Server(uvicorn.Config(make_app(), host="127.0.0.1", port=port, log_level="warning"))
        print(f"live board: http://127.0.0.1:{port}/")
        task = asyncio.create_task(server.serve())
        if replay_path:
            await asyncio.sleep(1.0)
            asyncio.create_task(replay(Path(replay_path), speed))
        await task

    asyncio.run(main())
