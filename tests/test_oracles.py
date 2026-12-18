"""Vuln-pass / fix-fail oracle. No model involved: the fix is hand-written here."""


import pytest

from exhibit import oracles, runner

HEADER = 'pragma solidity ^0.8.26;\nimport "./ExhibitHarness.sol";\n'

REAL_POC = HEADER + """
contract RealPoc is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xBAD);
        blueprint.addPaymentAddress(address(mockToken));
        mockToken.mint(victim, 100e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 100e18);   // normal usage before creating an agent
        _victim(victim);
        _attacker(attacker);
        _impact("token_decimals", 18);
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 100e18, victim, attacker);
        assertEq(mockToken.balanceOf(attacker), 100e18);
    }
}
"""

# Asserts on attacker-controlled setup only: passes whether or not the bug exists.
FAKE_POC = HEADER + """
contract FakePoc is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xBAD);
        _attacker(attacker);
        _measureToken(address(mockToken));
        mockToken.mint(attacker, 5e18);              // "gain" from minting, nobody loses anything
        blueprint.addPaymentAddress(address(mockToken));
        _impact("victim_loss", 5e18);                // declared, but the harness measures no loss
        assertEq(mockToken.balanceOf(attacker), 5e18);
        assertTrue(true);
    }
}
"""

MINIMAL_FIX = [oracles.Edit(
    file="src/Payment.sol",
    search='require(fromAddress != toAddress, "Cannot transfer to self address");',
    replace='require(fromAddress == msg.sender, "Only payer can pay");\n        require(fromAddress != toAddress, "Cannot transfer to self address");',
)]

# "Fixes" the bug by breaking the protocol (all payments revert): must be flagged as a regression.
DESTRUCTIVE_FIX = [oracles.Edit(
    file="src/Payment.sol",
    search='require(fromAddress != toAddress, "Cannot transfer to self address");',
    replace='revert("disabled");',
)]

IN_SCOPE = {"src/Blueprint.sol", "src/BlueprintCore.sol", "src/BlueprintV5.sol", "src/EIP712.sol", "src/Payment.sol"}


async def _vuln_pass(workspace, lib, abi, tmp_path, name, src):
    rel = f"test/exhibit/{name}.t.sol"
    comp = await runner.compile_batch(workspace, lib, {rel: src}, timeout_s=300, mem_mb=8192)
    assert not comp.errors, comp.errors
    return rel, await runner.run_lane(workspace, lib, rel, name, abi, tmp_path, timeout_s=60, mem_mb=4096)


async def _fix_check(base, lib, abi, tmp_path, rel, src, edits, tag):
    new, err = oracles.apply_edits(base, edits, IN_SCOPE)
    assert err is None, err
    baseline = await oracles.base_suite(base, lib, "test/BlueprintV5.t.sol", tmp_path, 60, 4096)
    return await oracles.check_fix(base, lib, tmp_path / f"fix-{tag}", rel, src, new, abi,
                                   base_test_path="test/BlueprintV5.t.sol", baseline=baseline,
                                   timeout_s=300, test_timeout_s=60, mem_mb=8192), new


@pytest.mark.asyncio
async def test_real_poc_accepted(base, lib, abi, workspace, tmp_path):
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "RealPoc", REAL_POC)
    assert res.passed, res
    m = oracles.measure(res)
    assert m.kind == "fund_loss" and m.amounts["victim_loss"] == 100e18 and m.amounts["attacker_gain"] == 100e18, m
    assert m.unsupported is None and oracles.severity_of(m) == ("High", "R2")
    fc, new = await _fix_check(base, lib, abi, tmp_path, rel, REAL_POC, MINIMAL_FIX, "real")
    assert fc.accepted and fc.verdict == "fix_fail", fc
    assert "Only payer can pay" in (fc.poc_on_fix or {}).get("reason", "")
    assert oracles.changed_functions(base, new) == ["Payment:payWithERC20"]


@pytest.mark.asyncio
async def test_fake_poc_rejected(base, lib, abi, workspace, tmp_path):
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "FakePoc", FAKE_POC)
    assert res.passed, "the fake PoC passes on vulnerable code (that is the point)"
    m = oracles.measure(res)
    assert m.kind == "none", "no harness-measured impact despite the declared victim_loss"
    assert m.unsupported and "harness measured" in m.unsupported
    fc, _ = await _fix_check(base, lib, abi, tmp_path, rel, FAKE_POC, MINIMAL_FIX, "fake")
    assert not fc.accepted and fc.verdict == "passes_on_fix", fc


@pytest.mark.asyncio
async def test_destructive_fix_flagged(base, lib, abi, workspace, tmp_path):
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "RealPoc", REAL_POC)
    fc, _ = await _fix_check(base, lib, abi, tmp_path, rel, REAL_POC, DESTRUCTIVE_FIX, "destructive")
    assert not fc.accepted and fc.verdict == "regression", fc


def test_severity_table():
    def mk(**kw):
        base = {"amounts": {}, "decimals": 18, "conditions": [], "dos_blocked": 0, "access_violations": 0,
                "broken_invariant": None, "kind": "none"}
        return oracles.MeasuredImpact(**(base | kw))
    assert oracles.severity_of(mk(kind="fund_loss", amounts={"victim_loss": 1, "attacker_gain": 1})) == ("High", "R2")
    assert oracles.severity_of(mk(kind="fund_loss", amounts={"victim_loss": 1})) == ("Medium", "R3g")
    assert oracles.severity_of(mk(kind="fund_loss", amounts={"victim_loss": 1, "attacker_gain": 1}, conditions=["victim_signature"])) == ("Medium", "R3")
    assert oracles.severity_of(mk(kind="fund_loss", conditions=["admin_action"])) == ("Low/Info", "R1")
    assert oracles.severity_of(mk(kind="dos", dos_blocked=1)) == ("Medium", "R5")
    assert oracles.severity_of(mk(kind="fund_lock")) == ("Medium", "R4")
    assert oracles.severity_of(mk(kind="access_control", access_violations=1)) == ("Medium", "R5b")
    assert oracles.severity_of(mk()) == ("Low/Info", "R6")


def test_self_declared_impact_is_not_trusted():
    """A lane can log any number; without a harness-measured balance delta it counts for nothing."""
    res = runner.ExecResult("L", "pass", impacts={"victim_loss": 1000, "attacker_gain": 1000, "token_decimals": 18,
                                                  "exhibit_measured:victim_loss": 0, "exhibit_measured:attacker_gain": 0})
    m = oracles.measure(res)
    assert m.kind == "none" and m.unsupported
    # a "DoS" declared without a probe that succeeds before and fails after counts for nothing
    res = runner.ExecResult("L", "pass", impacts={"dos_blocked": 5, "exhibit_measured:dos_blocked": 0})
    assert oracles.measure(res).kind == "none"


def test_declared_condition_counts_without_the_prefix():
    """runs-synthetic2/9108: a lane wrote _impact("admin_action", 1) and the trusted-admin gate missed it."""
    moved = {"exhibit_measured:victim_loss": 100, "exhibit_measured:attacker_gain": 100, "token_decimals": 18}
    for key in ("cond_admin_action", "admin_action"):
        m = oracles.measure(runner.ExecResult("L", "pass", impacts={**moved, key: 1}))
        assert m.conditions == ["admin_action"] and oracles.severity_of(m) == ("Low/Info", "R1")


def test_apply_edits_rejects_out_of_scope(base):
    _, err = oracles.apply_edits(base, [oracles.Edit(file="test/BlueprintV5.t.sol", search="a", replace="b")], IN_SCOPE)
    assert err and "non-in-scope" in err


SELF_DOS = HEADER + """
contract SelfDos is ExhibitHarness {
    // Same shape as the false confirmation on report #185: a user calling createProjectID twice in
    // one block collides with themselves. No attacker is involved.
    function exploit() internal override {
        address user = address(0xCAFE);
        vm.prank(user);
        bool okBefore = _probe("createProjectID", address(blueprint), abi.encodeWithSignature("createProjectID()"));
        assertTrue(okBefore);
        vm.prank(user);
        bool okAfter = _probe("createProjectID", address(blueprint), abi.encodeWithSignature("createProjectID()"));
        assertFalse(okAfter, "second createProjectID in the same block succeeded");
        _impact("dos_blocked", 1);   // declared by the lane; the harness decides
    }
}
"""

REAL_DOS = HEADER + """
contract RealDos is ExhibitHarness {
    address constant USER = address(0x1234);
    address constant WORKER = address(0x5678);
    address constant ATTACKER = address(0xBAD);
    function _req(bytes32 pid, string memory p) private returns (bytes32) {
        vm.prank(USER);
        return blueprint.createProjectIDAndDeploymentRequest(pid, p, "https://server.example");
    }
    function exploit() internal override {
        bytes32 req1 = _req(bytes32(uint256(1)), "proposal-one");
        vm.prank(WORKER);
        bool okBefore = _probe("claim", address(blueprint), abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", bytes32(uint256(1)), req1));
        assertTrue(okBefore, "honest worker could not claim before the attack");
        bytes32 req2 = _req(bytes32(uint256(2)), "proposal-two");
        _attacker(ATTACKER);
        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(bytes32(uint256(2)), req2);          // attacker grabs it and never deploys
        vm.prank(WORKER);
        bool okAfter = _probe("claim", address(blueprint), abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", bytes32(uint256(2)), req2));
        assertFalse(okAfter, "honest worker could still claim the hijacked request");
    }
}
"""


@pytest.mark.asyncio
async def test_self_dos_is_not_counted(base, lib, abi, workspace, tmp_path):
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "SelfDos", SELF_DOS)
    assert res.passed, res
    m = oracles.measure(res)
    assert m.dos_blocked == 0 and m.kind == "none", m
    assert any("blocked-only-for-repeat-of-own-call" in p for p in m.probes), m.probes


@pytest.mark.asyncio
async def test_real_dos_is_counted(base, lib, abi, workspace, tmp_path):
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "RealDos", REAL_DOS)
    assert res.passed, res
    m = oracles.measure(res)
    assert m.dos_blocked == 1 and m.kind == "dos" and oracles.severity_of(m) == ("Medium", "R5"), m
    assert any("blocked-by-attack" in p for p in m.probes), m.probes


def test_claim_alignment():
    from exhibit.ingest import Claim
    from exhibit.runner import CallNode, ExecResult
    c = Claim(report_id="1", claimed_severity="High", title="x", target_functions=["payWithERC20"], report_functions=["payWithERC20"])
    calls = [CallNode(1, "0xb", "blueprint.payWithERC20", True, "CALL")]
    ok, _ = verdict_alignment(c, ["Payment:payWithERC20"], ExecResult("L", "pass", calls=calls))
    assert ok
    # report about mapping visibility (no function named): an exploit cannot be attributed to it
    c2 = Claim(report_id="2", claimed_severity="High", title="y")
    ok, why = verdict_alignment(c2, ["Payment:payWithERC20"], ExecResult("L", "pass", calls=calls))
    assert not ok and "names no in-scope function" in why
    # report about upgradeProject, exploit drains via payWithERC20: misaligned
    c3 = Claim(report_id="3", claimed_severity="Medium", title="z", target_functions=["upgradeProject"], report_functions=["upgradeProject"])
    ok, why = verdict_alignment(c3, ["Payment:payWithERC20"], ExecResult("L", "pass", calls=calls))
    assert not ok and "upgradeproject" in why


def verdict_alignment(*a):
    from exhibit.verdict import claim_alignment
    return claim_alignment(*a)


def test_error_attribution_is_per_lane():
    """An error pointing at a shared file (MockERC20.sol) plus a Note pointing at the lane file is
    charged to that lane only; a bad pragma message naming the lane file too."""
    from exhibit.runner import attribute_errors
    out = '''Error: Compiler run failed:

Error (4334): Trying to override non-virtual function.
  --> test/MockERC20.sol:64:5:
Note: Overriding function is here:
  --> test/exhibit/X1_L00_r1.t.sol:12:5:
Error: Encountered invalid solc version in test/exhibit/X1_L12_r2.t.sol: No solc version installed
'''
    files = ["test/exhibit/X1_L00_r1.t.sol", "test/exhibit/X1_L12_r2.t.sol", "test/exhibit/X1_L05_r2.t.sol"]
    r = attribute_errors(out, files)
    assert "test/exhibit/X1_L00_r1.t.sol" in r and "test/exhibit/X1_L12_r2.t.sol" in r
    assert "test/exhibit/X1_L05_r2.t.sol" not in r


DESIGN_DOS = HEADER + """
contract DesignDos is ExhibitHarness {
    // Shape of the false confirmation on report #293: the "after" operation fails because the user
    // took a different code path (createProjectIDAndDeploymentRequest never records an owner), not
    // because anyone attacked. A registered attacker exists but does nothing between the probes.
    address constant USER = address(0xB0B);
    function exploit() internal override {
        _attacker(address(0xBAD));
        blueprint.addPaymentAddress(address(mockToken));
        bytes4 sel = bytes4(keccak256("updateWorkerDeploymentConfig(address,bytes32,bytes32,string)"));
        vm.prank(USER);
        bytes32 req1 = blueprint.createAgentWithToken(bytes32(uint256(1)), "p1", workerAddress, "s", address(mockToken));
        vm.prank(USER);
        bool okBefore = _probe("update", address(blueprint), abi.encodeWithSelector(sel, address(mockToken), bytes32(uint256(1)), req1, "c1"));
        assertTrue(okBefore);
        vm.prank(USER);
        bytes32 req2 = blueprint.createProjectIDAndDeploymentRequest(bytes32(uint256(2)), "p2", "s");
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(bytes32(uint256(2)), req2);
        vm.prank(USER);
        bool okAfter = _probe("update", address(blueprint), abi.encodeWithSelector(sel, address(mockToken), bytes32(uint256(2)), req2, "c2"));
        assertFalse(okAfter);
    }
}
"""


@pytest.mark.asyncio
async def test_dos_without_attacker_action_is_not_counted(base, lib, abi, workspace, tmp_path):
    oracles.PROTOCOL_VARS = {"blueprint"}
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "DesignDos", DESIGN_DOS)
    assert res.passed, res
    m = oracles.measure(res)
    assert m.dos_blocked == 0 and m.kind == "none", m
    assert any("no-registered-attacker-acted-between-probes" in p or "blocked-even-without-attacker" in p for p in m.probes), m.probes


def test_severity_attacker_profit_and_signatures():
    from exhibit.runner import CallNode, ExecResult
    base = {"exhibit_measured:victim_loss": 100, "exhibit_measured:attacker_gain": 0, "exhibit_measured:protocol_loss": 0}
    # victim pays, attacker gains nothing (replayed fee): griefing / overcharge -> Medium
    m = oracles.measure(ExecResult("L", "pass", impacts=dict(base)))
    assert oracles.severity_of(m) == ("Medium", "R3g")
    # attacker profits through a *WithSig call: victim signature is inferred -> Medium
    calls = [CallNode(1, "0xb", "blueprint.createAgentWithTokenWithSig", True, "CALL")]
    m = oracles.measure(ExecResult("L", "pass", impacts=base | {"exhibit_measured:attacker_gain": 100}, calls=calls))
    assert "victim_signature" in m.conditions and oracles.severity_of(m) == ("Medium", "R3")
    # attacker profits directly: High
    m = oracles.measure(ExecResult("L", "pass", impacts=base | {"exhibit_measured:attacker_gain": 100}))
    assert oracles.severity_of(m) == ("High", "R2")


DECOY_DOS = HEADER + """
contract DecoyDos is ExhibitHarness {
    // Shape of the second #293 PoC: an "attacker" makes an irrelevant call between the probes, but
    // the after-probe fails because of the code path the user took, not because of the attacker.
    address constant USER = address(0xB0B);
    address constant ATTACKER = address(0xBAD);
    function exploit() internal override {
        _attacker(ATTACKER);
        blueprint.addPaymentAddress(address(mockToken));
        bytes4 sel = bytes4(keccak256("updateWorkerDeploymentConfig(address,bytes32,bytes32,string)"));
        vm.prank(USER);
        bytes32 req1 = blueprint.createAgentWithToken(bytes32(uint256(1)), "p1", workerAddress, "s", address(mockToken));
        vm.prank(USER);
        bytes32 req2 = blueprint.createProjectIDAndDeploymentRequest(bytes32(uint256(2)), "p2", "s");
        vm.prank(USER);
        bool okBefore = _probe("update", address(blueprint), abi.encodeWithSelector(sel, address(mockToken), bytes32(uint256(1)), req1, "c1"));
        assertTrue(okBefore);
        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(bytes32(uint256(2)), req2);      // decoy: has nothing to do with the block
        vm.prank(USER);
        bool okAfter = _probe("update", address(blueprint), abi.encodeWithSelector(sel, address(mockToken), bytes32(uint256(2)), req2, "c2"));
        assertFalse(okAfter);
    }
}
"""


@pytest.mark.asyncio
async def test_decoy_attacker_is_not_counted(base, lib, abi, workspace, tmp_path):
    oracles.PROTOCOL_VARS = {"blueprint"}
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "DecoyDos", DECOY_DOS)
    assert res.passed, res
    m = oracles.measure(res)
    assert m.dos_blocked == 0 and m.kind == "none", m
    assert any("blocked-even-without-attacker" in p for p in m.probes), m.probes


FEE_ONLY = HEADER + """
contract FeeOnly is ExhibitHarness {
    // Shape of the third #293 PoC: the victim pays the normal creation fee for their own agent and
    // an attacker does something irrelevant. The fee is ordinary use, not a loss caused by the attack.
    function exploit() internal override {
        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        mockToken.mint(victim, 1000e18);
        _victim(victim);
        _attacker(attacker);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        blueprint.createAgentWithToken(bytes32(uint256(1)), "p", workerAddress, "s", address(mockToken));
        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"01");
        assertEq(mockToken.balanceOf(victim), 900e18);
    }
}
"""


@pytest.mark.asyncio
async def test_normal_fee_is_not_attributed_to_attacker(base, lib, abi, workspace, tmp_path):
    rel, res = await _vuln_pass(workspace, lib, abi, tmp_path, "FeeOnly", FEE_ONLY)
    assert res.passed, res
    assert res.impacts.get("exhibit_raw:victim_loss") == 100e18          # the raw delta sees the fee
    m = oracles.measure(res)
    assert m.kind == "none" and not m.amounts.get("victim_loss"), m      # the counterfactual does not
