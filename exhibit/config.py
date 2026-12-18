"""Runtime configuration. Every knob can be overridden from the environment (EXHIBIT_*)."""

from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE_DIR = Path(os.environ.get("EXHIBIT_CACHE", ROOT / "cache"))
RUNS_DIR = Path(os.environ.get("EXHIBIT_RUNS", ROOT / "runs"))


def _env(name: str, default):
    raw = os.environ.get(name)
    if raw is None:
        return default
    if isinstance(default, bool):
        return raw.lower() in {"1", "true", "yes", "on"}
    if isinstance(default, int):
        return int(raw)
    if isinstance(default, float):
        return float(raw)
    return raw


@dataclass
class LLMConfig:
    base_url: str = field(default_factory=lambda: _env("EXHIBIT_LLM_BASE_URL", "https://api.fireworks.ai/inference/v1"))
    model: str = field(default_factory=lambda: _env("EXHIBIT_LLM_MODEL", "auto"))
    # The key is read lazily from FIREWORKS_API_KEY (or EXHIBIT_LLM_API_KEY) and never written to disk.
    api_key_env: str = field(default_factory=lambda: _env("EXHIBIT_LLM_KEY_ENV", "FIREWORKS_API_KEY"))
    max_concurrency: int = field(default_factory=lambda: _env("EXHIBIT_LLM_CONCURRENCY", 32))
    timeout_s: float = field(default_factory=lambda: _env("EXHIBIT_LLM_TIMEOUT", 180.0))
    temperature: float = field(default_factory=lambda: _env("EXHIBIT_LLM_TEMPERATURE", 0.4))
    # reasoning models stream their thinking inside the same completion budget
    max_tokens: int = field(default_factory=lambda: _env("EXHIBIT_LLM_MAX_TOKENS", 12000))
    # reasoning effort for lane calls ("" = provider default). "low" cuts output ~40% on
    # deepseek-v4p1-flash; "none" makes Nexus Auto route to a different (non-reasoning) model.
    lane_reasoning_effort: str = field(default_factory=lambda: _env("EXHIBIT_LANE_REASONING_EFFORT", "low"))

    def api_key(self) -> str | None:
        return os.environ.get("EXHIBIT_LLM_API_KEY") or os.environ.get(self.api_key_env)


@dataclass
class SwarmConfig:
    # 12 x 5 is what every number in README.md was measured at. One lane matched it on Crestal but
    # verified 3/10 instead of 8/10 on held-out Rova (runs-ablation/), so breadth stays the default.
    lanes: int = field(default_factory=lambda: _env("EXHIBIT_LANES", 12))
    rounds: int = field(default_factory=lambda: _env("EXHIBIT_ROUNDS", 5))
    # Fraction of lanes killed after each round and replaced by branches of the leaders.
    cull_fraction: float = field(default_factory=lambda: _env("EXHIBIT_CULL", 0.25))
    forge_concurrency: int = field(default_factory=lambda: _env("EXHIBIT_FORGE_CONCURRENCY", max(2, (os.cpu_count() or 4) - 2)))
    token_budget: int = field(default_factory=lambda: _env("EXHIBIT_TOKEN_BUDGET", 800_000))
    forge_timeout_s: float = field(default_factory=lambda: _env("EXHIBIT_FORGE_TIMEOUT", 120.0))
    test_timeout_s: float = field(default_factory=lambda: _env("EXHIBIT_TEST_TIMEOUT", 60.0))
    memory_limit_mb: int = field(default_factory=lambda: _env("EXHIBIT_MEMORY_MB", 4096))
    # Fix candidates tried per passing PoC before giving up on fix-fail.
    fix_attempts: int = field(default_factory=lambda: _env("EXHIBIT_FIX_ATTEMPTS", 3))
    # Reports processed concurrently by `exhibit run`.
    report_concurrency: int = field(default_factory=lambda: _env("EXHIBIT_REPORT_CONCURRENCY", 3))


@dataclass
class ClusterConfig:
    threshold: float = field(default_factory=lambda: _env("EXHIBIT_CLUSTER_THRESHOLD", 0.5))
    text_threshold: float = field(default_factory=lambda: _env("EXHIBIT_TEXT_THRESHOLD", 0.35))
    w_fix: float = 0.5
    w_calls: float = 0.3
    w_storage: float = 0.2


@dataclass
class Config:
    llm: LLMConfig = field(default_factory=LLMConfig)
    swarm: SwarmConfig = field(default_factory=SwarmConfig)
    cluster: ClusterConfig = field(default_factory=ClusterConfig)
    seed: int = field(default_factory=lambda: _env("EXHIBIT_SEED", 1337))


def load() -> Config:
    return Config()
