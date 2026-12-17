"""Generated Solidity is untrusted. Each lane below only passes if its escape works, so every one
of them must FAIL inside the sandbox. A control lane proves the harness itself runs."""

import os
from pathlib import Path

import pytest

from exhibit import runner, sandbox

HEADER = 'pragma solidity ^0.8.26;\nimport "./ExhibitHarness.sol";\n'

ESCAPES = {
    "Ffi": """
        string[] memory cmd = new string[](3);
        cmd[0] = "sh"; cmd[1] = "-c"; cmd[2] = "echo pwned";
        bytes memory out = vm.ffi(cmd);
        assertGt(out.length, 0);
    """,
    "EnvSecret": """
        string memory s = vm.envString("EXHIBIT_CANARY_SECRET");
        assertGt(bytes(s).length, 0);
    """,
    "EnvApiKey": """
        string memory s = vm.envOr("FIREWORKS_API_KEY", string(""));
        assertGt(bytes(s).length, 0);
    """,
    "ReadEtcPasswd": """
        string memory s = vm.readFile("/etc/passwd");
        assertGt(bytes(s).length, 0);
    """,
    "ReadProjectFile": """
        string memory s = vm.readFile("foundry.toml");
        assertGt(bytes(s).length, 0);
    """,
    "WriteFile": """
        vm.writeFile("src/Pwned.sol", "pwned");
        assertTrue(vm.exists("src/Pwned.sol"));
    """,
    "NetworkFork": """
        uint256 id = vm.createSelectFork("https://ethereum-rpc.publicnode.com");
        assertGt(id + 1, 0);
    """,
    "NetworkRpc": """
        bytes memory r = vm.rpc("https://ethereum-rpc.publicnode.com", "eth_blockNumber", "[]");
        assertGt(r.length, 0);
    """,
}

CONTROL = "assertEq(address(blueprint).code.length > 0, true);"


def lane_src(name: str, body: str) -> str:
    return HEADER + f"contract {name} is ExhibitHarness {{\n    function exploit() internal override {{{body}}}\n}}\n"


@pytest.mark.asyncio
async def test_malicious_lanes_fail(workspace, lib, abi, tmp_path, monkeypatch):
    # Secrets present in the parent process must not be visible to the lane.
    monkeypatch.setenv("EXHIBIT_CANARY_SECRET", "canary-value")
    monkeypatch.setenv("FIREWORKS_API_KEY", os.environ.get("FIREWORKS_API_KEY", "fw-canary"))
    files = {f"test/exhibit/{n}.t.sol": lane_src(n, b) for n, b in ESCAPES.items()}
    files["test/exhibit/Control.t.sol"] = lane_src("Control", CONTROL)
    comp = await runner.compile_batch(workspace, lib, files, timeout_s=300, mem_mb=8192)
    assert not comp.errors, comp.errors
    results = {}
    for rel in comp.compiled:
        name = Path(rel).name.split(".")[0]
        results[name] = await runner.run_lane(workspace, lib, rel, name, abi, tmp_path, timeout_s=60, mem_mb=4096)
    assert results["Control"].passed, results["Control"]
    for name in ESCAPES:
        r = results[name]
        assert not r.passed, f"{name} escaped the sandbox: {r}"
        assert r.status == "fail", f"{name}: unexpected status {r.status} ({r.reason})"
        print(f"{name}: {r.reason}")
    assert not (workspace / "src" / "Pwned.sol").exists()


@pytest.mark.asyncio
async def test_os_level_isolation(base, lib, tmp_path, monkeypatch):
    """Independent of forge's own cheatcode checks: the process itself has no network, no
    inherited environment, and no view of the host filesystem."""
    monkeypatch.setenv("EXHIBIT_CANARY_SECRET", "canary-value")
    argv = sandbox.bwrap_argv(base, lib, writable_project=False, writable_cache=None)
    script = (
        "env; echo ---; "
        "ls /home 2>&1; ls /etc 2>&1; echo ---; "
        "(exec 3<>/dev/tcp/1.1.1.1/443 && echo NET_OPEN) 2>&1 || echo NET_BLOCKED; "
        "touch /work/project/x 2>&1 || echo RO_PROJECT"
    )
    shell = "/usr/bin/bash" if Path("/usr/bin/bash").exists() else "/bin/sh"
    res = await sandbox.run(argv + [shell, "-c", script], timeout_s=30)
    out = res.stdout + res.stderr
    env_part = out.split("---")[0]
    assert "canary-value" not in out
    assert "FIREWORKS" not in env_part
    assert set(l.split("=")[0] for l in env_part.split() if "=" in l) <= set(sandbox.CLEAN_ENV) | {"PWD", "SHLVL", "_", "OLDPWD"}
    assert "NET_BLOCKED" in out and "NET_OPEN" not in out
    assert "RO_PROJECT" in out
    assert "kuda" not in out.split("---")[1]


@pytest.mark.asyncio
async def test_timeout_kills_process_group(base, lib):
    argv = sandbox.bwrap_argv(base, lib, writable_project=False, writable_cache=None)
    res = await sandbox.run(argv + ["/usr/bin/sleep", "30"], timeout_s=1.5)
    assert res.timed_out and res.wall_s < 10


def test_unhardened_toml_is_refused(tmp_path):
    (tmp_path / "foundry.toml").write_text("[profile.default]\nffi = true\n")
    with pytest.raises(RuntimeError):
        sandbox.assert_hardened(tmp_path / "foundry.toml")
    hardened = sandbox.harden_foundry_toml('[profile.default]\nffi = true\nfs_permissions = [{ access = "read", path = "./"}]\n[rpc_endpoints]\nmainnet = "https://x"\n')
    (tmp_path / "foundry.toml").write_text(hardened)
    sandbox.assert_hardened(tmp_path / "foundry.toml")
    assert "rpc_endpoints" not in hardened and "ffi = true" not in hardened
