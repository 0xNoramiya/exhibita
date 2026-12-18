"""Contest checkout, hardened config, cached build, base-test detection, lane context pack."""

from __future__ import annotations

import asyncio
import hashlib
import json
import os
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
    src_project = ensure_checkout(c)
    key = harness_source(detect_base_test(c, src_project)) + (json.dumps(c.foundry_overrides) if c.foundry_overrides else "")
    harness_hash = hashlib.sha256(key.encode()).hexdigest()[:16]
    if stamp.exists() and not force:
        try:
            if json.loads(stamp.read_text()).get("harness") == harness_hash:
                return base
        except (ValueError, OSError):
            pass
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
    # A concrete subclass forces codegen of the harness in the base build (an abstract contract alone
    # is only type-checked), so harness bugs such as "Stack too deep" fail here, not in every lane.
    (base / LANE_TEST_DIR / "HarnessCheck.sol").write_text(
        '// SPDX-License-Identifier: UNLICENSED\npragma solidity ^0.8.20;\nimport "./ExhibitHarness.sol";\n'
        'contract HarnessCheck is ExhibitHarness { function exploit() internal override {} }\n')
    toml = base / "foundry.toml"
    text = toml.read_text()
    for key, value in c.foundry_overrides.items():
        text, n = re.subn(rf"^{key}\s*=.*$", f"{key} = {value}", text, count=1, flags=re.M)
        if not n:
            raise RuntimeError(f"foundry override {key}: not set in {toml}")
    toml.write_text(sandbox.harden_foundry_toml(text))
    bus.emit("env", contest=c.name, stage="build", status="start")
    t0 = time.monotonic()
    res = await sandbox.forge(base, lib_dir(c), ["build", "--offline"], writable_project=True, timeout_s=900, mem_mb=8192)
    if not res.ok:
        raise RuntimeError(f"base build failed:\n{res.stdout[-3000:]}\n{res.stderr[-3000:]}")
    stamp.write_text(json.dumps({"built_at": time.time(), "build_s": time.monotonic() - t0, "commit": c.code_commit, "harness": harness_hash}))
    bus.emit("env", contest=c.name, stage="build", status="done", seconds=round(time.monotonic() - t0, 1))
    return base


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


def _parents(src: str, name: str) -> list[str]:
    m = re.search(rf"\bcontract\s+{name}\s+is\s+([^{{]+)\{{", src)
    return [p.strip().split("(")[0] for p in m.group(1).split(",")] if m else []


def _inherit_from_parents(bt: BaseTest, project: Path) -> BaseTest:
    """Add state variables and helpers that the base test inherits from other test contracts (an
    abstract base like Rova's LaunchTestBase holds the deployed contracts and setup helpers)."""
    bodies = {}
    for f in sorted((project / "test").rglob("*.sol")):
        if LANE_TEST_DIR in str(f.relative_to(project)):
            continue
        src = f.read_text()
        for name, body in _contracts_in(src):
            bodies.setdefault(name, (src, body))
    seen, queue = {bt.contract}, _parents(bodies[bt.contract][0], bt.contract) if bt.contract in bodies else []
    while queue:
        parent = queue.pop(0)
        if parent in seen or parent not in bodies:
            continue
        seen.add(parent)
        src, body = bodies[parent]
        bt.state_vars += [l.strip() for l in body.split("function")[0].splitlines() if l.strip().endswith(";")]
        for hm in re.finditer(r"function\s+(\w+)\s*\(", body):
            s = _function_src(body, hm.group(1))
            if s and hm.group(1) != "setUp" and not hm.group(1).startswith("test"):
                bt.helpers.append(s)
        queue += _parents(src, parent)
    return bt


def detect_base_test(c: contests.Contest, project: Path) -> BaseTest:
    in_scope_names = {Path(p).stem for p in c.in_scope}
    best: BaseTest | None = None
    pinned_file, _, pinned_contract = c.base_test.partition("::")
    files = [project / pinned_file] if pinned_file else sorted((project / "test").glob("*.t.sol"))
    for f in files:
        src = f.read_text()
        imports = re.findall(r"^import .*?;", src, re.M)
        for name, body in _contracts_in(src):
            setup = _function_src(body, "setUp")
            if not setup or (pinned_contract and name != pinned_contract):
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
        raise RuntimeError(f"no test contract with setUp() found{' matching ' + c.base_test if c.base_test else ''}")
    return _inherit_from_parents(best, project)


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
    rel = os.path.relpath(bt.path, LANE_TEST_DIR)
    addr_logs = "\n".join(
        f'        emit log_named_address("exhibit_addr:{name}", address({name}));' for _, name in contract_vars(bt)
    )
    # Auto-register any ERC20 mock held by the base test so the harness can snapshot balances.
    token_regs = "\n".join(
        f'        _measureToken(address({name}));' for t, name in contract_vars(bt) if "ERC20" in t
    )
    return f"""// SPDX-License-Identifier: UNLICENSED
// Generated by Exhibit A. Not written by a model. Lanes inherit this and implement exploit().
//
// Impact is MEASURED BY THE HARNESS, not declared by the lane:
//   _measureToken / _victim / _attacker / _protocol  register what to watch. Fund impact is the
//       difference between the real run and an attacker-free replay from the first registration
//       (exhibit_measured:victim_loss / attacker_gain / protocol_loss); raw deltas are exhibit_raw:*.
//   _probe(label, target, data)  call a legitimate operation before the attack (must succeed) and
//       a FRESH legitimate operation after it (must fail) under the same label (different request,
//       different user or different args). Counted only if the after-call is not just a repeat of
//       the before-call by the same sender.
//   _bypass(label, target, data)  perform an action that should be forbidden; if the call
//       succeeds it is counted as an access-control violation.
pragma solidity ^0.8.20;

import {{Vm, VmSafe}} from "forge-std/Vm.sol";
import {{{bt.contract}}} from "{rel}";

abstract contract ExhibitHarness is {bt.contract} {{
    /// The lane's exploit. Must assert its own success and register what it measured.
    function exploit() internal virtual;

    function _impact(string memory key, uint256 value) internal {{
        emit log_named_uint(key, value);
    }}

    // ---- balance measurement -----------------------------------------------------------------
    address[] private _tokens;
    address[] private _victims;
    address[] private _attackers;
    address[] private _protocols;
    mapping(address => mapping(address => uint256)) private _before; // token => party => balance
    mapping(address => mapping(address => bool)) private _beforeSet;

    function _snap(address token, address party) private {{
        if (!_beforeSet[token][party]) {{
            _before[token][party] = _bal(token, party);
            _beforeSet[token][party] = true;
        }}
    }}

    function _measureToken(address token) internal {{
        _tokens.push(token);
        for (uint256 i; i < _victims.length; i++) _snap(token, _victims[i]);
        for (uint256 i; i < _attackers.length; i++) _snap(token, _attackers[i]);
        for (uint256 i; i < _protocols.length; i++) _snap(token, _protocols[i]);
    }}

    // Counterfactual baseline for fund impact: the state when the first party is registered.
    uint256 private _fundSnap;
    bool private _fundSnapSet;

    /// Marker call: its position in the state diff tells the replay where the baseline was taken.
    function exhibitMark() external {{}}

    function _fundBaseline() private {{
        if (_fundSnapSet) return;
        _fundSnapSet = true;
        _fundSnap = vm.snapshotState();
        this.exhibitMark();
    }}

    function _victim(address a) internal {{ _fundBaseline(); _victims.push(a); for (uint256 i; i < _tokens.length; i++) _snap(_tokens[i], a); }}
    function _attacker(address a) internal {{
        _fundBaseline();
        _attackers.push(a);
        emit log_named_address("exhibit_role:attacker", a);
        for (uint256 i; i < _tokens.length; i++) _snap(_tokens[i], a);
    }}
    function _protocol(address a) internal {{ _fundBaseline(); _protocols.push(a); for (uint256 i; i < _tokens.length; i++) _snap(_tokens[i], a); }}

    function _bal(address token, address party) private view returns (uint256) {{
        (bool ok, bytes memory d) = token.staticcall(abi.encodeWithSelector(0x70a08231, party));
        return ok && d.length >= 32 ? abi.decode(d, (uint256)) : 0;
    }}

    // ---- probes ------------------------------------------------------------------------------
    struct Probe {{
        address target; bytes firstData; bool firstOk; uint256 snap;
        bytes lastData; bool lastOk; bool called;
    }}
    mapping(bytes32 => Probe) private _probes;
    string[] private _probeLabels;

    /// Call a legitimate operation before the attack (expect true) and a fresh one after it (expect
    /// false) under the same label. The harness snapshots the state at the first probe and later
    /// replays every call between the probes except the attacker's: the block counts only if the
    /// operation succeeds in that replay, i.e. the attacker's calls caused it.
    function _probe(string memory label, address target, bytes memory data) internal returns (bool ok) {{
        emit log_named_bytes(string.concat("exhibit_probe_call:", label), data);
        bytes32 k = keccak256(bytes(label));
        Probe storage p = _probes[k];
        if (!p.called) {{
            p.snap = vm.snapshotState();
        }}
        (ok,) = target.call(data);
        p = _probes[k];
        if (!p.called) {{
            p.called = true; p.target = target; p.firstData = data; p.firstOk = ok;
            _probeLabels.push(label);
        }} else {{
            p.lastData = data; p.lastOk = ok;
        }}
    }}

    string[] private _violations;

    /// Perform an action that should be forbidden; returns true if it succeeded (the violation).
    function _bypass(string memory label, address target, bytes memory data) internal returns (bool ok) {{
        (ok,) = target.call(data);
        if (ok) _violations.push(label);
    }}

    // ---- entry point -------------------------------------------------------------------------
    function test_exhibit() public {{
{addr_logs}
{token_regs}
        vm.startMappingRecording();
        vm.startStateDiffRecording();
        exploit();
        Vm.AccountAccess[] memory acc = vm.stopAndReturnStateDiff();
        _exhibitWrites(acc);
        _exhibitReport();
        // Both controls revert state; copy everything they read from storage first.
        ProbeCopy[] memory ps = _copyProbes();
        address[] memory attackers = _attackers;
        FundState memory f = _fundReal();
        (uint256 fundSnap, bool fundSnapSet) = (_fundSnap, _fundSnapSet);
        _exhibitFundControl(acc, f, fundSnap, fundSnapSet);
        _exhibitDosControl(acc, ps, attackers);
    }}

    struct ProbeCopy {{ string label; address target; bytes firstData; bool firstOk; uint256 snap; bytes lastData; bool lastOk; }}

    /// Decide which blocked probes count as DoS (all checks use the state diff, whose accessor is
    /// the real, pranked sender):
    ///   was-already-failing / still-ok          the probes do not show a block
    ///   blocked-only-for-repeat-of-own-call     same sender + same calldata: the first call blocks
    ///                                           the second (self-inflicted, e.g. createProjectID twice)
    ///   blocked-even-without-attacker           counterfactual: revert to the first probe, replay every
    ///                                           top-level call up to the last probe EXCEPT the registered
    ///                                           attackers', retry the last probe -> it still fails, so
    ///                                           the attacker did not cause the block (design or setup)
    ///   blocked-by-attack                       the last probe succeeds without the attacker's calls
    function _copyProbes() private view returns (ProbeCopy[] memory ps) {{
        uint256 n = _probeLabels.length;
        ps = new ProbeCopy[](n);
        for (uint256 i; i < n; i++) {{
            Probe storage p = _probes[keccak256(bytes(_probeLabels[i]))];
            ps[i] = ProbeCopy(_probeLabels[i], p.target, p.firstData, p.firstOk, p.snap, p.lastData, p.lastOk);
        }}
    }}

    function _exhibitDosControl(Vm.AccountAccess[] memory acc, ProbeCopy[] memory ps, address[] memory attackers) private {{
        uint256 n = ps.length;
        uint256 dos;
        for (uint256 i; i < n; i++) {{
            ProbeCopy memory p = ps[i];
            string memory verdict_;
            if (!p.firstOk) verdict_ = " :was-already-failing";
            else if (p.lastOk || p.lastData.length == 0) verdict_ = " :still-ok";
            else {{
                (uint256 i1, uint256 i2, bool found) = _findProbeCalls(acc, p);
                if (!found) verdict_ = " :probe-calls-not-found";
                else if (acc[i1].accessor == acc[i2].accessor && keccak256(p.firstData) == keccak256(p.lastData))
                    verdict_ = " :blocked-only-for-repeat-of-own-call";
                else if (_succeedsWithoutAttackers(acc, i1, i2, p, attackers)) {{ verdict_ = " :blocked-by-attack"; dos++; }}
                else verdict_ = " :blocked-even-without-attacker";
            }}
            emit log_named_string("exhibit_probe", string.concat(p.label, verdict_));
        }}
        emit log_named_uint("exhibit_measured:dos_blocked", dos);
    }}

    function _findProbeCalls(Vm.AccountAccess[] memory acc, ProbeCopy memory p) private pure returns (uint256 i1, uint256 i2, bool found) {{
        bytes32 h1 = keccak256(p.firstData);
        bytes32 h2 = keccak256(p.lastData);
        bool f1; bool f2;
        for (uint256 j; j < acc.length; j++) {{
            if (acc[j].kind != VmSafe.AccountAccessKind.Call || acc[j].account != p.target) continue;
            bytes32 h = keccak256(acc[j].data);
            if (!f1 && h == h1) {{ i1 = j; f1 = true; }}
            if (h == h2) {{ i2 = j; f2 = true; }}
        }}
        found = f1 && f2 && i2 > i1;
    }}

    function _isAttacker(address a, address[] memory attackers) private pure returns (bool) {{
        for (uint256 k; k < attackers.length; k++) if (attackers[k] == a) return true;
        return false;
    }}

    function _succeedsWithoutAttackers(Vm.AccountAccess[] memory acc, uint256 i1, uint256 i2, ProbeCopy memory p, address[] memory attackers)
        private returns (bool ok)
    {{
        vm.revertToState(p.snap);
        uint64 top = acc[i1].depth;
        for (uint256 j = i1; j < i2; j++) {{
            Vm.AccountAccess memory x = acc[j];
            if (x.kind != VmSafe.AccountAccessKind.Call || x.depth != top) continue;
            if (x.account == address(vm) || x.account == address(this)) continue;
            if (_isAttacker(x.accessor, attackers)) continue;
            if (x.accessor != address(this)) vm.prank(x.accessor);
            (bool ignored,) = x.account.call{{value: x.value}}(x.data);
            ignored;
        }}
        if (acc[i2].accessor != address(this)) vm.prank(acc[i2].accessor);
        (ok,) = p.target.call(p.lastData);
    }}

    /// Fund impact attributable to the attacker. Revert to the baseline (first party registration),
    /// replay every top-level call made after it EXCEPT the registered attackers', and compare
    /// balances: what the victims/protocol hold in the attacker-free world minus what they hold in
    /// the real run is the loss the attack caused. Ordinary payments (fees the victim intended to
    /// pay) happen in both runs and cancel out.
    struct FundState {{ address[] toks; address[] vs; address[] as_; address[] pr; uint256[] realV; uint256[] realA; uint256[] realP; }}

    function _exhibitFundControl(Vm.AccountAccess[] memory acc, FundState memory f, uint256 fundSnap, bool fundSnapSet) private {{
        uint256 mark = _findMark(acc);
        uint256[3] memory out; // victim loss, attacker gain, protocol loss
        if (fundSnapSet && mark != type(uint256).max && f.as_.length > 0) {{
            vm.revertToState(fundSnap);
            _replayWithoutAttackers(acc, mark, f.as_);
            out = _fundCompare(f);
            emit log_named_string("exhibit_fund_control", "attacker-free replay done");
        }} else {{
            emit log_named_string("exhibit_fund_control", "no baseline or no registered attacker: no attributable fund impact");
        }}
        emit log_named_uint("exhibit_measured:victim_loss", out[0]);
        emit log_named_uint("exhibit_measured:attacker_gain", out[1]);
        emit log_named_uint("exhibit_measured:protocol_loss", out[2]);
    }}

    function _fundReal() private view returns (FundState memory f) {{
        f.toks = _tokens; f.vs = _victims; f.as_ = _attackers; f.pr = _protocols;
        f.realV = _balances(f.toks, f.vs);
        f.realA = _balances(f.toks, f.as_);
        f.realP = _balances(f.toks, f.pr);
    }}

    function _balances(address[] memory toks, address[] memory parties) private view returns (uint256[] memory b) {{
        b = new uint256[](toks.length * parties.length);
        for (uint256 t; t < toks.length; t++)
            for (uint256 i; i < parties.length; i++) b[t * parties.length + i] = _bal(toks[t], parties[i]);
    }}

    function _findMark(Vm.AccountAccess[] memory acc) private view returns (uint256) {{
        for (uint256 j; j < acc.length; j++) {{
            if (acc[j].kind == VmSafe.AccountAccessKind.Call && acc[j].account == address(this)
                && acc[j].data.length >= 4 && bytes4(acc[j].data) == this.exhibitMark.selector) return j;
        }}
        return type(uint256).max;
    }}

    function _replayWithoutAttackers(Vm.AccountAccess[] memory acc, uint256 mark, address[] memory attackers) private {{
        uint64 top = acc[mark].depth;
        for (uint256 j = mark + 1; j < acc.length; j++) {{
            Vm.AccountAccess memory x = acc[j];
            if (x.kind != VmSafe.AccountAccessKind.Call || x.depth != top) continue;
            if (x.account == address(vm) || x.account == address(this)) continue;
            if (_isAttacker(x.accessor, attackers)) continue;
            if (x.accessor != address(this)) vm.prank(x.accessor);
            (bool ignored,) = x.account.call{{value: x.value}}(x.data);
            ignored;
        }}
    }}

    /// [max victim loss, max attacker gain, max protocol loss] of the real run vs the replay.
    function _fundCompare(FundState memory f) private view returns (uint256[3] memory out) {{
        uint256[] memory cfV = _balances(f.toks, f.vs);
        uint256[] memory cfA = _balances(f.toks, f.as_);
        uint256[] memory cfP = _balances(f.toks, f.pr);
        for (uint256 k; k < cfV.length; k++) if (cfV[k] > f.realV[k] && cfV[k] - f.realV[k] > out[0]) out[0] = cfV[k] - f.realV[k];
        for (uint256 k; k < cfA.length; k++) if (f.realA[k] > cfA[k] && f.realA[k] - cfA[k] > out[1]) out[1] = f.realA[k] - cfA[k];
        for (uint256 k; k < cfP.length; k++) if (cfP[k] > f.realP[k] && cfP[k] - f.realP[k] > out[2]) out[2] = cfP[k] - f.realP[k];
    }}

    function _exhibitReport() private {{
        uint256 vLoss; uint256 aGain; uint256 pLoss;
        for (uint256 t; t < _tokens.length; t++) {{
            for (uint256 i; i < _victims.length; i++) {{
                uint256 b = _before[_tokens[t]][_victims[i]]; uint256 a = _bal(_tokens[t], _victims[i]);
                emit log_named_int(string.concat("exhibit_bal:victim:", vm.toString(_tokens[t]), ":", vm.toString(_victims[i])), int256(a) - int256(b));
                if (b > a && b - a > vLoss) vLoss = b - a;
            }}
            for (uint256 i; i < _attackers.length; i++) {{
                uint256 b = _before[_tokens[t]][_attackers[i]]; uint256 a = _bal(_tokens[t], _attackers[i]);
                emit log_named_int(string.concat("exhibit_bal:attacker:", vm.toString(_tokens[t]), ":", vm.toString(_attackers[i])), int256(a) - int256(b));
                if (a > b && a - b > aGain) aGain = a - b;
            }}
            for (uint256 i; i < _protocols.length; i++) {{
                uint256 b = _before[_tokens[t]][_protocols[i]]; uint256 a = _bal(_tokens[t], _protocols[i]);
                emit log_named_int(string.concat("exhibit_bal:protocol:", vm.toString(_tokens[t]), ":", vm.toString(_protocols[i])), int256(a) - int256(b));
                if (b > a && b - a > pLoss) pLoss = b - a;
            }}
        }}
        // raw deltas since registration; the attributable impact comes from _exhibitFundControl
        emit log_named_uint("exhibit_raw:victim_loss", vLoss);
        emit log_named_uint("exhibit_raw:attacker_gain", aGain);
        emit log_named_uint("exhibit_raw:protocol_loss", pLoss);
        emit log_named_uint("exhibit_measured:access_violations", _violations.length);
        for (uint256 i; i < _violations.length; i++) emit log_named_string("exhibit_violation", _violations[i]);
    }}

    function _exhibitWrites(Vm.AccountAccess[] memory acc) private {{
        // Ordered call log with the real msg.sender (accessor): the execution trace records the
        // test contract as caller even under vm.prank, the state diff records the pranked sender.
        for (uint256 i; i < acc.length; i++) {{
            if (acc[i].kind != VmSafe.AccountAccessKind.Call) continue;
            if (acc[i].account == address(vm) || acc[i].account == address(this)) continue;
            emit log_named_bytes(
                string.concat("exhibit_call:", vm.toString(acc[i].accessor), ":", vm.toString(acc[i].account), ":", acc[i].reverted ? "0" : "1"),
                acc[i].data
            );
        }}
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


def all_function_names(project: Path, files: list[str]) -> list[str]:
    """Every function declared in the in-scope sources, internal ones included: reports name
    internal helpers (e.g. createCommonProjectIDAndDeploymentRequest) as often as public entry points."""
    names: set[str] = set()
    for rel in files:
        names.update(re.findall(r"\bfunction\s+(\w+)\s*\(", (project / rel).read_text()))
    return sorted(names)


def strip_comments(src: str) -> str:
    """Drop comments and blank lines from Solidity (prompt size). String literals are left alone."""
    parts = re.split(r'("(?:\\.|[^"\\])*")', src)
    for i in range(0, len(parts), 2):
        parts[i] = re.sub(r"/\*.*?\*/", "", parts[i], flags=re.S)
        parts[i] = re.sub(r"//[^\n]*", "", parts[i])
    out = "".join(parts)
    return "\n".join(l.rstrip() for l in out.splitlines() if l.strip())


@dataclass
class ContextPack:
    contest: str
    main_contract: str
    base_test: BaseTest
    in_scope_source: dict[str, str]
    signatures: list[str]
    mocks: dict[str, str] = field(default_factory=dict)
    prompt_notes: dict[str, str] = field(default_factory=dict)

    def render(self, max_source_chars: int = 60000) -> str:
        parts = [f"### In-scope source ({self.contest})"]
        budget = max_source_chars
        for path, src in self.in_scope_source.items():
            src = strip_comments(src)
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
    notes = {"pragma": source_pragma(srcs), "imports": default_imports(c, bt), **c.prompt_notes}
    return ContextPack(c.name, c.main_contract, bt, srcs, signatures(project, list(c.in_scope)), mocks, notes)


def source_pragma(srcs: dict[str, str]) -> str:
    """The in-scope code's own version requirement: the project's pinned solc satisfies it, while a
    newer constant in the prompt would leave every lane file uncompilable."""
    for src in srcs.values():
        if m := re.search(r"^pragma solidity ([^;]+);", src, re.M):
            return m.group(1).strip()
    raise ValueError("no pragma solidity line in the in-scope sources")


def default_imports(c: contests.Contest, bt: BaseTest) -> str:
    """Lane files live in LANE_TEST_DIR, so spell out the relative paths instead of letting lanes guess."""
    paths = [os.path.relpath(p, LANE_TEST_DIR) for p in c.in_scope]
    return (", ".join(f'"{p}"' for p in paths) + f', the base test "{os.path.relpath(bt.path, LANE_TEST_DIR)}"'
            ' and "forge-std/..." files')


async def main(contest_name: str = "crestal") -> None:
    c = contests.get(contest_name)
    base = await prepare_base(c)
    cp = context_pack(c, base)
    print("base test:", cp.base_test.path, cp.base_test.contract, cp.base_test.score)
    print("signatures:", len(cp.signatures), "context chars:", len(cp.render()))


if __name__ == "__main__":
    asyncio.run(main())
