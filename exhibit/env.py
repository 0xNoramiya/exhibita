"""Contest checkout, hardened config, cached build, base-test detection, lane context pack."""

from __future__ import annotations

import asyncio
import json
import re
import subprocess
import time
from dataclasses import asdict, dataclass, field
from pathlib import Path

from . import contests, sandbox
from .config import CACHE_DIR
from .events import bus

LANE_TEST_DIR = "test/exhibit"


def contest_dir(c: contests.Contest) -> Path:
    return CACHE_DIR / "contests" / c.name


def ensure_checkout(c: contests.Contest) -> Path:
    """Clone code + judging repos at the pinned commits (idempotent)."""
    root = contest_dir(c)
    root.mkdir(parents=True, exist_ok=True)
    code = root / "code"
    if not code.exists():
        subprocess.run(["git", "clone", "-q", c.code_repo, str(code)], check=True)
    head = subprocess.run(["git", "-C", str(code), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    if head != c.code_commit:
        subprocess.run(["git", "-C", str(code), "checkout", "-q", c.code_commit], check=True)
    subprocess.run(["git", "-C", str(code), "submodule", "update", "--init", "--recursive", "-q"], check=True)
    judging = root / "judging"
    if not judging.exists():
        subprocess.run(["git", "clone", "-q", f"https://github.com/{c.judging_repo}.git", str(judging)], check=True)
        subprocess.run(["git", "-C", str(judging), "checkout", "-q", c.judging_commit], check=True)
    return code / c.project_dir


def base_dir(c: contests.Contest) -> Path:
    return contest_dir(c) / "base"


def lib_dir(c: contests.Contest) -> Path:
    return contest_dir(c) / "code" / c.project_dir / "lib"


async def prepare_base(c: contests.Contest, force: bool = False) -> Path:
    """Copy the project (minus lib/, mounted read-only), harden foundry.toml, build once in the
    sandbox at /work/project. Later workspaces copy out/ + cache/ and only compile new tests."""
    src = ensure_checkout(c)
    base = base_dir(c)
    stamp = base / ".exhibit-built"
    if stamp.exists() and not force:
        return base
    if base.exists():
        subprocess.run(["rm", "-rf", str(base)], check=True)
    base.mkdir(parents=True)
    for item in src.iterdir():
        if item.name in {"lib", "out", "cache", "broadcast", ".git", "node_modules", "artifacts"}:
            continue
        subprocess.run(["cp", "-a", str(item), str(base / item.name)], check=True)
    (base / "lib").mkdir()
    (base / LANE_TEST_DIR).mkdir(parents=True, exist_ok=True)
    bt = detect_base_test(c, base)
    (base / LANE_TEST_DIR / "ExhibitHarness.sol").write_text(harness_source(bt))
    toml = base / "foundry.toml"
    toml.write_text(sandbox.harden_foundry_toml(toml.read_text()))
    bus.emit("env", contest=c.name, stage="build", status="start")
    t0 = time.monotonic()
    res = await sandbox.forge(base, lib_dir(c), ["build", "--offline"], writable_project=True, timeout_s=900, mem_mb=8192)
    if not res.ok:
        raise RuntimeError(f"base build failed:\n{res.stdout[-3000:]}\n{res.stderr[-3000:]}")
    stamp.write_text(json.dumps({"built_at": time.time(), "build_s": time.monotonic() - t0, "commit": c.code_commit}))
    bus.emit("env", contest=c.name, stage="build", status="done", seconds=round(time.monotonic() - t0, 1))
    return base


# ------------------------------------------------------------------------------------------
# Base test detection


@dataclass
class BaseTest:
    path: str  # relative to project, e.g. test/BlueprintV5.t.sol
    contract: str
    score: float
    setup_src: str
    state_vars: list[str]
    helpers: list[str]  # internal/public helper function sources (e.g. signature generation)
    imports: list[str]


def _contracts_in(src: str) -> list[tuple[str, str]]:
    """(name, body) for each contract in a Solidity file (brace matching)."""
    out = []
    for m in re.finditer(r"\bcontract\s+(\w+)[^{]*\{", src):
        depth, i = 1, m.end()
        while depth and i < len(src):
            depth += {"{": 1, "}": -1}.get(src[i], 0)
            i += 1
        out.append((m.group(1), src[m.end(): i - 1]))
    return out


def _function_src(body: str, name: str) -> str | None:
    m = re.search(rf"function\s+{name}\s*\(", body)
    if not m:
        return None
    i = body.index("{", m.end())
    depth, j = 1, i + 1
    while depth and j < len(body):
        depth += {"{": 1, "}": -1}.get(body[j], 0)
        j += 1
    return body[m.start(): j]


def detect_base_test(c: contests.Contest, project: Path) -> BaseTest:
    in_scope_names = {Path(p).stem for p in c.in_scope}
    best: BaseTest | None = None
    for f in sorted((project / "test").glob("*.t.sol")):
        src = f.read_text()
        imports = re.findall(r"^import .*?;", src, re.M)
        for name, body in _contracts_in(src):
            setup = _function_src(body, "setUp")
            if not setup:
                continue
            deployed = set(re.findall(r"new\s+(\w+)\s*\(", setup))
            score = 10 * len(deployed & in_scope_names) + 2 * len(deployed) + setup.count(";") * 0.5
            if c.main_contract and c.main_contract in deployed:
                score += 20
            helpers = []
            for hm in re.finditer(r"function\s+(\w+)\s*\(", body):
                fn = hm.group(1)
                if fn == "setUp" or fn.startswith("test"):
                    continue
                s = _function_src(body, fn)
                if s:
                    helpers.append(s)
            state_vars = [l.strip() for l in body.split("function")[0].splitlines() if l.strip().endswith(";")]
            cand = BaseTest(str(f.relative_to(project)), name, score, setup, state_vars, helpers, imports)
            if best is None or cand.score > best.score:
                best = cand
    if best is None:
        raise RuntimeError("no test contract with setUp() found")
    return best


# ------------------------------------------------------------------------------------------
# Harness: the only test entry point. Lanes write `exploit()`; the harness records which storage
# the exploit wrote (resolved to root slots, so mapping keys do not matter) and the addresses of
# the deployed contracts, both as structured logs for fingerprint.py.

STATE_VAR_RX = re.compile(r"^([A-Z]\w*)\s+(?:public\s+|internal\s+|private\s+)?(\w+)\s*;")


def contract_vars(bt: BaseTest) -> list[tuple[str, str]]:
    out = []
    for line in bt.state_vars:
        m = STATE_VAR_RX.match(line)
        if m:
            out.append((m.group(1), m.group(2)))
    return out


def harness_source(bt: BaseTest) -> str:
    rel = "../" + Path(bt.path).name
    addr_logs = "\n".join(
        f'        emit log_named_address("exhibit_addr:{name}", address({name}));' for _, name in contract_vars(bt)
    )
    return f"""// SPDX-License-Identifier: UNLICENSED
// Generated by Exhibit A. Not written by a model. Lanes inherit this and implement exploit().
pragma solidity ^0.8.20;

import {{Vm}} from "forge-std/Vm.sol";
import {{{bt.contract}}} from "{rel}";

abstract contract ExhibitHarness is {bt.contract} {{
    /// The lane's exploit. Must assert its own success and emit impact via _impact().
    function exploit() internal virtual;

    function _impact(string memory key, uint256 value) internal {{
        emit log_named_uint(key, value);
    }}

    function test_exhibit() public {{
{addr_logs}
        vm.startMappingRecording();
        vm.startStateDiffRecording();
        exploit();
        Vm.AccountAccess[] memory acc = vm.stopAndReturnStateDiff();
        _exhibitWrites(acc);
    }}

    function _exhibitWrites(Vm.AccountAccess[] memory acc) private {{
        for (uint256 i; i < acc.length; i++) {{
            Vm.StorageAccess[] memory s = acc[i].storageAccesses;
            for (uint256 j; j < s.length; j++) {{
                if (!s[j].isWrite || s[j].reverted || s[j].previousValue == s[j].newValue) continue;
                address a = s[j].account;
                if (a == address(this) || a == address(vm)) continue;
                emit log_named_bytes32(string.concat("exhibit_sstore:", vm.toString(a)), _exhibitRoot(a, s[j].slot));
            }}
        }}
    }}

    /// Walk mapping parents back to the declared slot so mapping keys drop out of the fingerprint.
    function _exhibitRoot(address a, bytes32 slot) private returns (bytes32) {{
        for (uint256 depth; depth < 8; depth++) {{
            bool found;
            bytes32 parent;
            for (uint256 off; off < 6 && off <= uint256(slot); off++) {{
                (found,, parent) = vm.getMappingKeyAndParentOf(a, bytes32(uint256(slot) - off));
                if (found) break;
            }}
            if (!found) return slot;
            slot = parent;
        }}
        return slot;
    }}
}}
"""


# ------------------------------------------------------------------------------------------
# Context pack


SIG_RX = re.compile(r"function\s+(\w+)\s*\(([^)]*)\)\s*([^{;]*)")


def signatures(project: Path, files: list[str]) -> list[str]:
    out = []
    for rel in files:
        src = (project / rel).read_text()
        for name, body in _contracts_in(src):
            for m in SIG_RX.finditer(body):
                mods = " ".join(m.group(3).split())
                if re.search(r"\b(public|external)\b", mods):
                    out.append(f"{name}.{m.group(1)}({' '.join(m.group(2).split())}) {mods}")
    return out


@dataclass
class ContextPack:
    contest: str
    main_contract: str
    base_test: BaseTest
    in_scope_source: dict[str, str]
    signatures: list[str]
    mocks: dict[str, str] = field(default_factory=dict)

    def render(self, max_source_chars: int = 60000) -> str:
        parts = [f"### In-scope source ({self.contest})"]
        budget = max_source_chars
        for path, src in self.in_scope_source.items():
            chunk = src if len(src) <= budget else src[:budget] + "\n// ... truncated ..."
            budget -= len(chunk)
            parts.append(f"// ===== {path} =====\n{chunk}")
        parts.append("### Public/external functions\n" + "\n".join(self.signatures))
        bt = self.base_test
        parts.append(
            f"### Base test contract `{bt.contract}` in `{bt.path}` (your test MUST inherit it)\n"
            + "\n".join(bt.imports) + "\n\n// state variables\n" + "\n".join(bt.state_vars)
            + "\n\n" + bt.setup_src + "\n\n// helpers available to inheriting tests\n" + "\n\n".join(bt.helpers)
        )
        for path, src in self.mocks.items():
            parts.append(f"### Mock available: {path}\n{src}")
        return "\n\n".join(parts)

    def to_json(self) -> dict:
        return asdict(self)


def context_pack(c: contests.Contest, project: Path) -> ContextPack:
    bt = detect_base_test(c, project)
    srcs = {p: (project / p).read_text() for p in c.in_scope}
    mocks = {}
    for f in sorted((project / "test").glob("*.sol")):
        if not f.name.endswith(".t.sol") and "Mock" in f.name:
            mocks[str(f.relative_to(project))] = f.read_text()
    return ContextPack(c.name, c.main_contract, bt, srcs, signatures(project, list(c.in_scope)), mocks)


async def main(contest_name: str = "crestal") -> None:
    c = contests.get(contest_name)
    base = await prepare_base(c)
    cp = context_pack(c, base)
    print("base test:", cp.base_test.path, cp.base_test.contract, cp.base_test.score)
    print("signatures:", len(cp.signatures), "context chars:", len(cp.render()))


if __name__ == "__main__":
    asyncio.run(main())
