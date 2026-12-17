"""Single client for every model call. OpenAI-compatible Chat Completions against Fireworks.

  * Base URL, model and key are configurable (EXHIBIT_LLM_BASE_URL / EXHIBIT_LLM_MODEL /
    FIREWORKS_API_KEY). Default: https://api.fireworks.ai/inference/v1, model "auto" (Nexus Auto).
  * Only Authorization + Content-Type headers are sent: no Anthropic/OpenAI provider headers, so
    Nexus Auto routes to Fireworks-hosted open-weight models where Ultra-fast applies.
  * A refused key (401/403) is fatal: LLMAuthError carries the HTTP status and body. There is no
    fallback to any other provider, ever.
  * Every call is streamed and measured: role, prompt/completion tokens, time to first token,
    wall time, tokens/sec, and the routed model name. Metrics go to the event bus and the
    per-report call log (used for evidence bundles and for the 100 tok/s replay).
"""

from __future__ import annotations

import asyncio
import contextvars
import json
import os
import random
import time
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any, TypeVar

import httpx
from pydantic import BaseModel, ValidationError

from .config import ROOT, LLMConfig
from .events import bus

T = TypeVar("T", bound=BaseModel)

current_report: contextvars.ContextVar[str | None] = contextvars.ContextVar("current_report", default=None)
current_lane: contextvars.ContextVar[str | None] = contextvars.ContextVar("current_lane", default=None)


class LLMAuthError(RuntimeError):
    def __init__(self, status: int, body: str, base_url: str, model: str):
        super().__init__(f"model endpoint refused the key: HTTP {status} from {base_url} (model={model})\n{body}")
        self.status, self.body = status, body


class LLMQuotaError(LLMAuthError):
    """The plan's usage cap was reached (HTTP 429 usage_limit_reached). Fatal like a refused key:
    continuing would only produce empty lanes and fake UNCONFIRMED verdicts."""

    def __init__(self, status: int, body: str, base_url: str, model: str):
        RuntimeError.__init__(self, f"model plan usage cap reached: HTTP {status} from {base_url} (model={model})\n{body}")
        self.status, self.body = status, body


class LLMError(RuntimeError):
    pass


class BudgetExceeded(RuntimeError):
    pass


@dataclass
class CallRecord:
    role: str
    report: str | None
    lane: str | None
    model_requested: str
    model_served: str | None
    prompt_tokens: int
    completion_tokens: int
    usage_reported: bool
    ttft_s: float | None
    wall_s: float
    gen_s: float  # wall from first token to last token
    tokens_per_s: float  # completion_tokens / gen_s (decode speed)
    started_at: float
    # (seconds since start, cumulative completion chars) sampled ~every 50 ms, for replay
    stream_marks: list[tuple[float, int]] = field(default_factory=list)
    ok: bool = True
    error: str | None = None
    truncated: bool = False
    reasoning_chars: int = 0
    content_chars: int = 0
    reasoning_tokens: int = 0
    cached_prompt_tokens: int = 0
    cost_usd: float = 0.0  # as reported by the provider in the usage block
    reasoning_effort: str | None = None


def _load_dotenv() -> None:
    p = ROOT / ".env"
    if p.exists():
        for line in p.read_text().splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                k, v = line.split("=", 1)
                os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))


class LLM:
    def __init__(self, cfg: LLMConfig | None = None, token_budget: int | None = None):
        _load_dotenv()
        self.cfg = cfg or LLMConfig()
        key = self.cfg.api_key()
        if not key:
            raise LLMAuthError(0, f"no API key: set {self.cfg.api_key_env} (or put it in .env, which is gitignored)",
                               self.cfg.base_url, self.cfg.model)
        self._key = key
        self._client = httpx.AsyncClient(
            base_url=self.cfg.base_url,
            timeout=httpx.Timeout(self.cfg.timeout_s, connect=20),
            headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
            limits=httpx.Limits(max_connections=self.cfg.max_concurrency * 2, max_keepalive_connections=self.cfg.max_concurrency),
        )
        self._sem = asyncio.Semaphore(self.cfg.max_concurrency)
        self.calls: list[CallRecord] = []
        self.token_budget = token_budget
        self.tokens_used = 0
        self._json_mode_ok = True

    async def aclose(self) -> None:
        await self._client.aclose()

    # ---------------------------------------------------------------------------------------

    async def chat(self, messages: list[dict], *, role: str, max_tokens: int | None = None,
                   temperature: float | None = None, json_mode: bool = False,
                   reasoning_effort: str | None = None) -> tuple[str, CallRecord]:
        if self.token_budget is not None and self.tokens_used >= self.token_budget:
            raise BudgetExceeded(f"token budget {self.token_budget} exhausted")
        body: dict[str, Any] = {
            "model": self.cfg.model,
            "messages": messages,
            "max_tokens": max_tokens or self.cfg.max_tokens,
            "temperature": self.cfg.temperature if temperature is None else temperature,
            "stream": True,
            "stream_options": {"include_usage": True},
        }
        if json_mode and self._json_mode_ok:
            body["response_format"] = {"type": "json_object"}
        if reasoning_effort:
            body["reasoning_effort"] = reasoning_effort
        async with self._sem:
            for attempt in range(4):
                try:
                    return await self._stream(body, role)
                except LLMAuthError:
                    raise
                except _JsonModeUnsupported:
                    self._json_mode_ok = False
                    body.pop("response_format", None)
                except (httpx.TransportError, _Retryable) as e:
                    if attempt == 3:
                        raise LLMError(f"{role} call failed after retries: {e}") from e
                    await asyncio.sleep(1.5 * 2**attempt + random.random())
        raise LLMError("unreachable")

    async def _stream(self, body: dict, role: str) -> tuple[str, CallRecord]:
        t0 = time.monotonic()
        started = time.time()
        ttft = None          # first *content* delta (the answer the caller can use)
        t_first = None       # first delta of any kind (reasoning or content)
        t_last = t0
        text_parts: list[str] = []
        chars = 0            # content chars
        rchars = 0           # reasoning chars (models such as deepseek-v4p1-flash stream `reasoning_content`)
        marks: list[tuple[float, int]] = []
        usage: dict = {}
        served = None
        finish = None
        last_emit = t0
        lane, report = current_lane.get(), current_report.get()
        async with self._client.stream("POST", "/chat/completions", json=body) as resp:
            if resp.status_code in (401, 403):
                raise LLMAuthError(resp.status_code, (await resp.aread()).decode(errors="replace")[:2000], self.cfg.base_url, self.cfg.model)
            if resp.status_code == 400:
                err = (await resp.aread()).decode(errors="replace")
                if "response_format" in body and ("response_format" in err or "json" in err.lower()):
                    raise _JsonModeUnsupported(err)
                raise LLMError(f"HTTP 400: {err[:1500]}")
            if resp.status_code == 429 or resp.status_code >= 500:
                body_txt = (await resp.aread()).decode(errors="replace")
                if resp.status_code == 429 and ("usage_limit" in body_txt or "usage cap" in body_txt):
                    raise LLMQuotaError(429, body_txt[:2000], self.cfg.base_url, self.cfg.model)
                raise _Retryable(f"HTTP {resp.status_code}: {body_txt[:500]}")
            if resp.status_code != 200:
                raise LLMError(f"HTTP {resp.status_code}: {(await resp.aread()).decode(errors='replace')[:1500]}")
            async for line in resp.aiter_lines():
                if not line.startswith("data:"):
                    continue
                payload = line[5:].strip()
                if payload == "[DONE]":
                    break
                try:
                    chunk = json.loads(payload)
                except json.JSONDecodeError:
                    continue
                served = chunk.get("model") or served
                if chunk.get("usage"):
                    usage = chunk["usage"]
                for ch in chunk.get("choices") or []:
                    if ch.get("finish_reason"):
                        finish = ch["finish_reason"]
                    delta = ch.get("delta") or {}
                    rc = delta.get("reasoning_content") or delta.get("reasoning") or ""
                    c = delta.get("content") or ""
                    if not (rc or c):
                        continue
                    now = time.monotonic()
                    if t_first is None:
                        t_first = now
                    if c and ttft is None:
                        ttft = now - t0
                    t_last = now
                    rchars += len(rc)
                    if c:
                        text_parts.append(c)
                        chars += len(c)
                    total_chars = chars + rchars
                    if not marks or now - t0 - marks[-1][0] >= 0.05:
                        marks.append((round(now - t0, 3), total_chars, chars))
                    if now - last_emit >= 0.15:
                        last_emit = now
                        bus.emit("llm_progress", role=role, report=report, lane=lane, chars=chars, reasoning_chars=rchars,
                                 est_tokens=total_chars // 4, elapsed=round(now - t0, 3), ttft=round(ttft, 3) if ttft is not None else None)
        wall = time.monotonic() - t0
        text = "".join(text_parts)
        total_chars = chars + rchars
        reported = bool(usage)
        completion = int(usage.get("completion_tokens") or max(1, total_chars // 4))
        prompt = int(usage.get("prompt_tokens") or sum(len(m.get("content") or "") for m in body["messages"]) // 4)
        # decode window: first streamed token (reasoning or content) to last one
        gen_s = max(t_last - (t_first or t0), 1e-3)
        marks.append((round(t_last - t0, 3), total_chars, chars))
        rec = CallRecord(role, report, lane, body["model"], served, prompt, completion, reported,
                         (ttft if ttft is not None else (t_first - t0 if t_first else None)), wall, gen_s,
                         completion / gen_s if completion > 1 else 0.0, started, marks,
                         truncated=(finish == "length"), reasoning_chars=rchars, content_chars=chars,
                         reasoning_tokens=int((usage.get("completion_tokens_details") or {}).get("reasoning_tokens") or 0),
                         cached_prompt_tokens=int((usage.get("prompt_tokens_details") or {}).get("cached_tokens") or 0),
                         cost_usd=float(usage.get("cost") or 0.0), reasoning_effort=body.get("reasoning_effort"))
        self.tokens_used += prompt + completion
        self.calls.append(rec)
        bus.emit("llm_call", **{k: v for k, v in asdict(rec).items() if k != "stream_marks"})
        return text, rec

    # ---------------------------------------------------------------------------------------

    async def structured(self, messages: list[dict], schema: type[T], *, role: str, max_tokens: int | None = None,
                         temperature: float | None = None) -> tuple[T, list[CallRecord]]:
        """Request JSON, validate with Pydantic, retry once with the validation error appended."""
        recs = []
        msgs = list(messages)
        last_err = None
        for _ in range(2):
            text, rec = await self.chat(msgs, role=role, max_tokens=max_tokens, temperature=temperature, json_mode=True)
            recs.append(rec)
            try:
                return schema.model_validate_json(_extract_json(text)), recs
            except (ValidationError, ValueError) as e:
                last_err = e
                msgs = msgs + [
                    {"role": "assistant", "content": text[:6000]},
                    {"role": "user", "content": f"That output failed validation:\n{str(e)[:2000]}\nReturn ONLY a corrected JSON object matching the schema."},
                ]
        raise LLMError(f"structured output invalid after retry: {last_err}")


class _Retryable(Exception):
    pass


class _JsonModeUnsupported(Exception):
    pass


def _extract_json(text: str) -> str:
    t = text.strip()
    if t.startswith("```"):
        t = t.split("\n", 1)[1] if "\n" in t else t
        t = t.rsplit("```", 1)[0]
    # strip reasoning preambles some open models emit
    if "</think>" in t:
        t = t.split("</think>", 1)[1]
    s, e = t.find("{"), t.rfind("}")
    if s == -1 or e == -1:
        raise ValueError("no JSON object in output")
    return t[s: e + 1]


def strip_reasoning(text: str) -> str:
    return text.split("</think>", 1)[1] if "</think>" in text else text


async def probe(cfg: LLMConfig | None = None) -> dict:
    """One tiny call to check the key and show which model Nexus Auto routed to."""
    llm = LLM(cfg)
    try:
        text, rec = await llm.chat([{"role": "user", "content": "Reply with the single word: ready"}], role="probe", max_tokens=2000)
        return {"ok": True, "reply": strip_reasoning(text).strip()[:80], "model_served": rec.model_served,
                "ttft_s": rec.ttft_s, "tokens_per_s": round(rec.tokens_per_s, 1), "usage_reported": rec.usage_reported}
    finally:
        await llm.aclose()


def save_calls(calls: list[CallRecord], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps([asdict(c) for c in calls], indent=1))
