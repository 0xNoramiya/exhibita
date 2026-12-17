"""Compile and run lane tests through the sandbox, and turn forge output into execution signals.

Round pipeline (see NOTES.md for the measurements behind it):
  1. batch-compile every lane's file in one solc job inside the sandbox (writable workspace);
     on errors, attribute them to files, set the broken files aside, rebuild the rest;
  2. run each compiled lane in its own sandbox: read-only workspace + private writable cache/.
"""

from __future__ import annotations

import asyncio
import json
import re
import shutil
from dataclasses import asdict, dataclass, field
from pathlib import Path

from . import sandbox
from .env import LANE_TEST_DIR

ERR_LOC_RX = re.compile(r"-->\s+(\S+?\.sol):(\d+):(\d+)")
CHEATCODE = "0x7109709ecfa91a80626ff3989d68f67f5b1dd12d"
CONSOLE = "0x000000000000000000636f6e736f6c652e6c6f67"
ERROR_STRING = "08c379a0"
PANIC = "4e487b71"


# ------------------------------------------------------------------------------------------
# ABI index (selector -> name, storage slot -> variable) from compiled artifacts


@dataclass
class AbiIndex:
    selectors: dict[str, str] = field(default_factory=dict)  # "ae533087" -> "Payment.payWithERC20"
    slots: dict[str, dict[int, str]] = field(default_factory=dict)  # contract -> slot -> label
    errors: dict[str, str] = field(default_factory=dict)  # custom error selector -> name
    owner_only: set[str] = field(default_factory=set)  # admin setup functions (onlyOwner)

    @classmethod
    def build(cls, out_dir: Path, prefer: list[str], sources: dict[str, str] | None = None) -> "AbiIndex":
        idx = cls()
        for src in (sources or {}).values():
            for m in re.finditer(r"function\s+(\w+)\s*\([^)]*\)([^{;]*)\{", src):
                if re.search(r"\bonlyOwner\b", m.group(2)):
                    idx.owner_only.add(m.group(1))
        files = sorted(out_dir.rglob("*.json"), key=lambda p: (p.stem not in prefer, str(p)))
        for f in files:
            if f.parent.name == "build-info":
                continue
            try:
                art = json.loads(f.read_text())
            except Exception:
                continue
            name = f.stem
            for sig, sel in (art.get("methodIdentifiers") or {}).items():
                idx.selectors.setdefault(sel, f"{name}.{sig.split('(')[0]}")
            for item in art.get("abi") or []:
                if item.get("type") == "error":
                    sig = f"{item['name']}({','.join(i['type'] for i in item['inputs'])})"
                    idx.errors.setdefault(_selector(sig), item["name"])
            layout = art.get("storageLayout") or {}
            if layout.get("storage") and name in prefer:
                idx.slots[name] = {int(s["slot"]): s["label"] for s in layout["storage"]}
        return idx

    def name(self, data: str) -> str:
        sel = (data or "")[2:10]
        return self.selectors.get(sel, f"0x{sel}" if sel else "fallback")


def _selector(sig: str) -> str:
    return keccak(sig.encode())[:4].hex()


# Minimal keccak-256 (hashlib's sha3_256 uses different padding). Used for error selectors only.
def keccak(data: bytes) -> bytes:
    RC = [0x0000000000000001, 0x0000000000008082, 0x800000000000808A, 0x8000000080008000, 0x000000000000808B,
          0x0000000080000001, 0x8000000080008081, 0x8000000000008009, 0x000000000000008A, 0x0000000000000088,
          0x0000000080008009, 0x000000008000000A, 0x000000008000808B, 0x800000000000008B, 0x8000000000008089,
          0x8000000000008003, 0x8000000000008002, 0x8000000000000080, 0x000000000000800A, 0x800000008000000A,
          0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008]
    ROT = [[0, 36, 3, 41, 18], [1, 44, 10, 45, 2], [62, 6, 43, 15, 61], [28, 55, 25, 21, 56], [27, 20, 39, 8, 14]]
    M = (1 << 64) - 1
    rate = 136
    msg = bytearray(data) + b"\x01"
    while len(msg) % rate:
        msg.append(0)
    msg[-1] |= 0x80
    st = [[0] * 5 for _ in range(5)]
    for off in range(0, len(msg), rate):
        for i in range(rate // 8):
            st[i % 5][i // 5] ^= int.from_bytes(msg[off + 8 * i: off + 8 * i + 8], "little")
        for rnd in range(24):
            C = [st[x][0] ^ st[x][1] ^ st[x][2] ^ st[x][3] ^ st[x][4] for x in range(5)]
            D = [C[(x - 1) % 5] ^ (((C[(x + 1) % 5] << 1) | (C[(x + 1) % 5] >> 63)) & M) for x in range(5)]
            st = [[st[x][y] ^ D[x] for y in range(5)] for x in range(5)]
            B = [[0] * 5 for _ in range(5)]
            for x in range(5):
                for y in range(5):
                    r = ROT[x][y]
                    B[y][(2 * x + 3 * y) % 5] = ((st[x][y] << r) | (st[x][y] >> (64 - r))) & M if r else st[x][y]
            st = [[B[x][y] ^ ((~B[(x + 1) % 5][y]) & B[(x + 2) % 5][y]) for y in range(5)] for x in range(5)]
            st[0][0] ^= RC[rnd]
    out = b""
    for i in range(4):
        out += st[i % 5][i // 5].to_bytes(8, "little")
    return out


# ------------------------------------------------------------------------------------------
# Results


@dataclass
class CallNode:
    depth: int
    target: str
    fn: str
    success: bool
    kind: str
    revert: str | None = None


@dataclass
class ExecResult:
    lane: str
    status: str  # compile_error | pass | fail | timeout | infra_error
    reason: str | None = None
    compile_errors: str = ""
    logs: list[str] = field(default_factory=list)
    impacts: dict[str, int] = field(default_factory=dict)
    strings: dict[str, str] = field(default_factory=dict)
    addresses: dict[str, str] = field(default_factory=dict)  # name -> address
    sstores: list[tuple[str, str]] = field(default_factory=list)  # (contract name/address, var label/slot)
    attackers: list[str] = field(default_factory=list)  # addresses registered with _attacker()
    probe_calls: list[tuple[str, str]] = field(default_factory=list)  # (label, calldata) in call order
    acc_calls: list[tuple[str, str, bool, str]] = field(default_factory=list)  # (msg.sender, target, ok, calldata) in order
    calls: list[CallNode] = field(default_factory=list)
    gas: int | None = None
    wall_s: float = 0.0
    raw_path: str | None = None

    @property
    def passed(self) -> bool:
        return self.status == "pass"

    def call_path(self, in_scope_addrs: set[str]) -> list[str]:
        """Ordered state-changing calls from the test into in-scope contracts (depth 1)."""
        return [c.fn for c in self.calls if c.depth == 1 and c.kind == "CALL" and c.target.lower() in in_scope_addrs]

    def first_revert(self) -> CallNode | None:
        bad = [c for c in self.calls if not c.success and c.target != CHEATCODE]
        return max(bad, key=lambda c: c.depth) if bad else None

    def trace_text(self, limit: int = 40) -> str:
        lines = []
        for c in self.calls[:limit]:
            mark = "" if c.success else f"  <-- REVERT {c.revert or ''}"
            lines.append(f"{'  ' * c.depth}{c.kind} {c.fn}{mark}")
        return "\n".join(lines)

    def to_json(self) -> dict:
        d = asdict(self)
        d["calls"] = [asdict(c) for c in self.calls]
        return d


def decode_revert(output: str | None, abi: AbiIndex) -> str | None:
    if not output or output == "0x":
        return None
    h = output[2:]
    if h.startswith(ERROR_STRING) and len(h) >= 8 + 128:
        try:
            ln = int(h[8 + 64: 8 + 128], 16)
            return bytes.fromhex(h[8 + 128: 8 + 128 + 2 * ln]).decode(errors="replace")
        except ValueError:
            return h[:80]
    if h.startswith(PANIC):
        return f"Panic(0x{int(h[8:72] or '0', 16):x})"
    return abi.errors.get(h[:8], f"0x{h[:8]}")


def parse_test_json(stdout: str, lane: str, abi: AbiIndex) -> ExecResult:
    try:
        start = stdout.index("{")
        data = json.loads(stdout[start:])
    except (ValueError, json.JSONDecodeError):
        return ExecResult(lane, "infra_error", reason="could not parse forge JSON: " + stdout[:400])
    results = [r for suite in data.values() for name, r in suite["test_results"].items() if name.startswith("test_exhibit")]
    if not results:
        return ExecResult(lane, "infra_error", reason="test_exhibit not found in output")
    r = results[0]
    res = ExecResult(lane, "pass" if r["status"] == "Success" else "fail", reason=r.get("reason"))
    res.logs = r.get("decoded_logs") or []
    kind = r.get("kind") or {}
    res.gas = (kind.get("Unit") or {}).get("gas")
    for line in res.logs:
        k, _, v = line.partition(": ")
        k, v = k.strip(), v.strip()
        if k.startswith("exhibit_addr:"):
            res.addresses[k.split(":", 1)[1]] = v.lower()
        elif k == "exhibit_role:attacker":
            res.attackers.append(v.lower())
        elif k.startswith("exhibit_call:"):
            _, accessor, account, ok = k.split(":")
            res.acc_calls.append((accessor.lower(), account.lower(), ok == "1", v.lower()))
        elif k.startswith("exhibit_probe_call:"):
            res.probe_calls.append((k.split(":", 1)[1], v.lower()))
        elif k.startswith("exhibit_sstore:"):
            res.sstores.append((k.split(":", 1)[1].lower(), v.lower()))
        elif re.fullmatch(r"-?\d+", v):
            res.impacts[k] = int(v)
        elif k:
            res.strings[k] = v
    addr_names = {a: n for n, a in res.addresses.items()}
    for phase, trace in r.get("traces") or []:
        if phase != "Execution":
            continue
        for node in trace["arena"]:
            t = node["trace"]
            target = t["address"].lower()
            if target in (CHEATCODE, CONSOLE):
                continue
            fn = abi.name(t.get("data") or "") if t["kind"] != "CREATE" else "CREATE"
            if target in addr_names and "." in fn:
                fn = f"{addr_names[target]}.{fn.split('.', 1)[1]}"
            res.calls.append(CallNode(t["depth"], target, fn, bool(t["success"]), t["kind"],
                                      None if t["success"] else decode_revert(t.get("output"), abi)))
    # name sstore roots: contract name + declared variable where the root slot is a declared slot
    named = []
    for addr, root in res.sstores:
        cname = addr_names.get(addr, addr)
        label = root
        try:
            slot = int(root, 16)
            for contract, slots in abi.slots.items():
                if slot in slots and (cname.lower() in contract.lower() or contract.lower() in cname.lower() or len(abi.slots) == 1):
                    label = slots[slot]
                    break
            else:
                if slot < 2**16:
                    label = f"slot{slot}"
        except ValueError:
            pass
        named.append((cname, label))
    res.sstores = sorted(set(named))
    return res


PATH_RX = re.compile(r"(?:-->\s+|\bin\s+|\bat\s+)([\w./-]+\.sol)")


def attribute_errors(output: str, files: list[str]) -> dict[str, str]:
    """Split a forge/solc error dump into per-file chunks. Returns {file: errors}.

    A block can mention several paths (e.g. an override error points at MockERC20.sol and a Note
    points at the lane file). Every path in the block is considered and the lane file wins, so a
    lane's mistake is charged to that lane only instead of to the whole batch."""
    per: dict[str, list[str]] = {}
    blocks = re.split(r"\n(?=(?:Error|Warning)\s*(?:\(\d+\))?:)", output)
    for b in blocks:
        if not b.lstrip().startswith("Error"):
            continue
        mentioned = PATH_RX.findall(b)
        hits = [x for x in files if any(m.endswith(x) or m.endswith(Path(x).name) for m in mentioned)]
        for hit in hits or ["__unattributed__"]:
            per.setdefault(hit, []).append(b.strip()[:1500])
    return {k: "\n\n".join(v) for k, v in per.items()}


# ------------------------------------------------------------------------------------------
# Operations


@dataclass
class CompileOutcome:
    compiled: list[str]
    errors: dict[str, str]
    wall_s: float
    passes: int
    via_ir: list[str] = field(default_factory=list)


async def compile_batch(workspace: Path, lib: Path, files: dict[str, str], *, timeout_s: float, mem_mb: int,
                        max_passes: int | None = None) -> CompileOutcome:
    """Write {relpath: source} into the workspace and build them together in one solc job.

    A failing solc job produces no artifacts at all, so broken files are attributed from the error
    output, moved aside (.broken) and the rest is rebuilt. Files that fail only with "Stack too
    deep" get one retry with --via-ir (much slower, so only for those files). Previous lane files
    are removed first so every round starts from a clean, consistent cache."""
    lane_dir = workspace / LANE_TEST_DIR
    for old in lane_dir.glob("X*.t.sol*"):
        old.unlink()
    for rel, src in files.items():
        (workspace / rel).write_text(src)
    pending = list(files)
    errors: dict[str, str] = {}
    wall = 0.0
    passes = 0
    last_text = ""
    ok = False
    for passes in range(1, (max_passes or len(files) + 2) + 1):
        if not pending:
            ok = True
            break
        res = await sandbox.forge(workspace, lib, ["build", "--offline"], writable_project=True,
                                  timeout_s=timeout_s, mem_mb=mem_mb)
        wall += res.wall_s
        last_text = res.stdout + "\n" + res.stderr
        if res.ok:
            ok = True
            break
        per = attribute_errors(last_text, pending)
        bad = [f for f in pending if f in per]
        if not bad:
            msg = per.get("__unattributed__") or ("timeout" if res.timed_out else last_text[-2000:])
            for f in pending:
                errors[f] = msg
                (workspace / f).rename(workspace / (f + ".broken"))
            pending = []
            ok = True  # nothing left to compile
            break
        for f in bad:
            errors[f] = per[f]
            (workspace / f).rename(workspace / (f + ".broken"))
            pending.remove(f)
    if not ok:
        for f in pending:
            errors[f] = errors.get(f) or last_text[-2000:]
            if (workspace / f).exists():
                (workspace / f).rename(workspace / (f + ".broken"))
        pending = []

    # Stack-too-deep files are NOT retried here: via_ir is a project-wide solc setting and would
    # invalidate this workspace's cache. The swarm compiles them in a separate via_ir workspace.
    s2d = [f for f, e in errors.items() if "Stack too deep" in e]
    for f in s2d:
        errors.pop(f, None)
    return CompileOutcome([f for f in pending if f not in s2d], errors, wall, passes, s2d)


async def compile_via_ir(ws: Path, lib: Path, files: dict[str, str], *, timeout_s: float, mem_mb: int) -> tuple[list[str], dict[str, str], float]:
    """Compile files in a workspace whose profile has via_ir = true. Returns (compiled, errors, wall)."""
    lane_dir = ws / LANE_TEST_DIR
    for old in lane_dir.glob("X*.t.sol*"):
        old.unlink()
    for rel, src in files.items():
        (ws / rel).write_text(src)
    res = await sandbox.forge(ws, lib, ["build", "--offline"], writable_project=True, timeout_s=timeout_s, mem_mb=mem_mb)
    if res.ok:
        return list(files), {}, res.wall_s
    per = attribute_errors(res.stdout + "\n" + res.stderr, list(files))
    errs = {f: per.get(f) or (per.get("__unattributed__") or (res.stdout + res.stderr)[-1500:]) for f in files}
    return [], errs, res.wall_s


async def run_lane(workspace: Path, lib: Path, rel: str, lane: str, abi: AbiIndex, scratch: Path, *,
                   timeout_s: float, mem_mb: int, raw_dir: Path | None = None) -> ExecResult:
    cache = sandbox.lane_cache(workspace, scratch / f"cache-{lane}")
    try:
        res = await sandbox.forge(
            workspace, lib,
            ["test", "--offline", "--match-path", rel, "--match-test", "^test_exhibit", "-vvvv", "--json"],
            writable_cache=cache, timeout_s=timeout_s, mem_mb=mem_mb,
        )
    finally:
        shutil.rmtree(cache, ignore_errors=True)
    if res.timed_out:
        out = ExecResult(lane, "timeout", reason=f"killed after {timeout_s}s")
    elif "Compiling" in res.stdout[:200] and "{" not in res.stdout:
        out = ExecResult(lane, "infra_error", reason="unexpected recompilation in read-only run")
    else:
        out = parse_test_json(res.stdout, lane, abi)
        if out.status == "infra_error" and res.stderr:
            out.reason = (out.reason or "") + " | " + res.stderr[-600:]
    out.wall_s = res.wall_s
    if raw_dir is not None:
        raw_dir.mkdir(parents=True, exist_ok=True)
        p = raw_dir / f"{lane}.forge.json"
        p.write_text(res.stdout)
        if res.stderr:
            (raw_dir / f"{lane}.forge.stderr").write_text(res.stderr)
        out.raw_path = str(p)
    return out
