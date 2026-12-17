"""In-process event bus. Every module publishes here; the server fans events out over SSE and the
run recorder appends them to runs/<run>/events.jsonl so a finished run can be replayed exactly."""

from __future__ import annotations

import asyncio
import json
import time
from pathlib import Path
from typing import Any


class EventBus:
    def __init__(self) -> None:
        self._subscribers: set[asyncio.Queue] = set()
        self._sinks: list[Path] = []
        self.history: list[dict] = []
        self.t0 = time.time()

    def add_sink(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self._sinks.append(path)

    def emit(self, type_: str, **data: Any) -> dict:
        event = {"type": type_, "ts": time.time(), **data}
        self.history.append(event)
        line = json.dumps(event, default=str)
        for sink in self._sinks:
            with sink.open("a") as f:
                f.write(line + "\n")
        for q in list(self._subscribers):
            try:
                q.put_nowait(event)
            except asyncio.QueueFull:
                pass
        return event

    def subscribe(self, maxsize: int = 10000) -> asyncio.Queue:
        q: asyncio.Queue = asyncio.Queue(maxsize=maxsize)
        self._subscribers.add(q)
        return q

    def unsubscribe(self, q: asyncio.Queue) -> None:
        self._subscribers.discard(q)


bus = EventBus()
