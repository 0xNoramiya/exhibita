"""API + SSE stream for the live board.

GET /            the board (ui/index.html)
GET /events      Server-Sent Events: full history first, then live events
GET /api/eval    runs/eval.json
GET /runs/...    evidence bundles (read-only static files)
Replay mode re-emits a recorded runs/events.jsonl with its original timing (optionally sped up).
"""

from __future__ import annotations

import asyncio
import json
from pathlib import Path

import uvicorn
from starlette.applications import Starlette
from starlette.responses import FileResponse, JSONResponse, Response, StreamingResponse
from starlette.routing import Mount, Route
from starlette.staticfiles import StaticFiles

from .config import ROOT, RUNS_DIR
from .events import bus

UI_DIR = ROOT / "ui"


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


def make_app() -> Starlette:
    RUNS_DIR.mkdir(parents=True, exist_ok=True)
    return Starlette(routes=[
        Route("/", index),
        Route("/events", events),
        Route("/api/eval", api_eval),
        Route("/api/calls/{rid}", api_calls),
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


async def serve_background(port: int) -> asyncio.Task:
    server = uvicorn.Server(uvicorn.Config(make_app(), host="127.0.0.1", port=port, log_level="warning"))
    task = asyncio.create_task(server.serve())
    print(f"live board: http://127.0.0.1:{port}/")
    return task


def serve(port: int = 8000, replay_path: str | None = None, speed: float = 1.0) -> None:
    async def main():
        server = uvicorn.Server(uvicorn.Config(make_app(), host="127.0.0.1", port=port, log_level="warning"))
        print(f"live board: http://127.0.0.1:{port}/")
        task = asyncio.create_task(server.serve())
        if replay_path:
            await asyncio.sleep(1.0)
            asyncio.create_task(replay(Path(replay_path), speed))
        await task

    asyncio.run(main())
