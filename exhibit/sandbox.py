"""Isolated execution of forge for untrusted, LLM-generated Solidity.

Every forge process runs under bubblewrap with:
  * --unshare-all            new user, pid, ipc, uts, cgroup and *network* namespaces (no network)
  * env -i                   environment is exactly PATH + HOME (no API keys reach vm.envString)
  * a minimal filesystem     /usr read-only, foundry + solc binaries read-only, private /tmp,
                             project mounted at /work/project (read-only for test runs), the
                             contest's lib/ always read-only. Nothing else of the host exists.
  * hardened foundry.toml    ffi = false, fs_permissions = [], offline = true, no rpc endpoints
                             (written by env.py; asserted by `assert_hardened`)
  * rlimits                  RLIMIT_DATA (heap) cap, RLIMIT_FSIZE cap, no core dumps
  * hard timeout             the whole process group is SIGKILLed; --die-with-parent as backstop

Nothing here ever talks to a chain: there are no RPC endpoints and there is no network.
"""

from __future__ import annotations

import asyncio
import os
import re
import resource
import shutil
import signal
import time
from dataclasses import dataclass
from pathlib import Path

SANDBOX_ROOT = "/work/project"


def _find(names: list[str], candidates: list[Path]) -> Path:
    for n in names:
        p = shutil.which(n)
        if p:
            return Path(p).resolve()
    for c in candidates:
        if c.exists():
            return c.resolve()
    raise FileNotFoundError(f"none of {names} found")


HOME = Path.home()
BWRAP = _find(["bwrap"], [HOME / ".local/bin/bwrap"])
FORGE = _find(["forge"], [HOME / ".foundry/bin/forge"])
SVM_DIR = next((p for p in [HOME / ".local/share/svm", HOME / ".svm"] if p.exists()), None)


@dataclass
class ProcResult:
    returncode: int
    stdout: str
    stderr: str
    wall_s: float
    timed_out: bool
    cmd: list[str]

    @property
    def ok(self) -> bool:
        return self.returncode == 0 and not self.timed_out


def _limits(mem_mb: int):
    def apply():
        os.setsid()
        resource.setrlimit(resource.RLIMIT_DATA, (mem_mb * 2**20, mem_mb * 2**20))
        resource.setrlimit(resource.RLIMIT_FSIZE, (512 * 2**20, 512 * 2**20))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    return apply


def bwrap_argv(project: Path, lib: Path | None, *, writable_project: bool, writable_cache: Path | None,
               extra_ro: list[tuple[Path, str]] = ()) -> list[str]:
    argv = [
        str(BWRAP),
        "--unshare-all", "--die-with-parent", "--new-session",
        "--ro-bind", "/usr", "/usr",
        "--symlink", "usr/bin", "/bin",
        "--symlink", "usr/lib", "/lib",
        "--symlink", "usr/lib64", "/lib64",
        "--proc", "/proc",
        "--dev", "/dev",
        "--tmpfs", "/tmp",
        "--dir", "/tmp/home",
        "--ro-bind", str(FORGE.parent), "/opt/foundry",
    ]
    if SVM_DIR:
        argv += ["--ro-bind", str(SVM_DIR), "/tmp/home/.svm"]
        # foundry looks in $HOME/.svm and in $XDG_DATA_HOME/svm
        argv += ["--dir", "/tmp/home/.local", "--dir", "/tmp/home/.local/share", "--ro-bind", str(SVM_DIR), "/tmp/home/.local/share/svm"]
    argv += ["--bind" if writable_project else "--ro-bind", str(project), SANDBOX_ROOT]
    if lib is not None:
        argv += ["--ro-bind", str(lib), f"{SANDBOX_ROOT}/lib"]
    if writable_cache is not None:
        argv += ["--bind", str(writable_cache), f"{SANDBOX_ROOT}/cache"]
    for src, dst in extra_ro:
        argv += ["--ro-bind", str(src), dst]
    argv += ["--chdir", SANDBOX_ROOT]
    return argv


CLEAN_ENV = {"PATH": "/opt/foundry:/usr/bin:/bin", "HOME": "/tmp/home", "NO_COLOR": "1", "FOUNDRY_DISABLE_NIGHTLY_WARNING": "1"}


async def run(argv: list[str], *, timeout_s: float, mem_mb: int = 4096) -> ProcResult:
    t0 = time.monotonic()
    proc = await asyncio.create_subprocess_exec(
        *argv,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
        stdin=asyncio.subprocess.DEVNULL,
        env=dict(CLEAN_ENV),  # env -i: nothing from the parent environment survives
        preexec_fn=_limits(mem_mb),
    )
    timed_out = False
    try:
        out, err = await asyncio.wait_for(proc.communicate(), timeout=timeout_s)
    except asyncio.TimeoutError:
        timed_out = True
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        out, err = await proc.communicate()
    return ProcResult(
        returncode=proc.returncode if proc.returncode is not None else -9,
        stdout=out.decode(errors="replace"),
        stderr=err.decode(errors="replace"),
        wall_s=time.monotonic() - t0,
        timed_out=timed_out,
        cmd=argv,
    )


async def forge(project: Path, lib: Path | None, args: list[str], *, writable_project: bool = False,
                writable_cache: Path | None = None, timeout_s: float = 120, mem_mb: int = 4096) -> ProcResult:
    assert_hardened(project / "foundry.toml")
    argv = bwrap_argv(project, lib, writable_project=writable_project, writable_cache=writable_cache)
    argv += ["/opt/foundry/forge", *args]
    return await run(argv, timeout_s=timeout_s, mem_mb=mem_mb)


# ------------------------------------------------------------------------------------------
# foundry.toml hardening


def harden_foundry_toml(text: str) -> str:
    """Return the project's foundry.toml with every escape hatch closed."""
    lines = []
    skip_section = False
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("["):
            skip_section = bool(re.match(r"\[(rpc_endpoints|etherscan)", stripped))
            if skip_section:
                continue
        if skip_section:
            continue
        if re.match(r"(ffi|fs_permissions|offline|eth_rpc_url|fork_url|rpc_endpoints|allow_paths|unchecked_cheatcode_artifacts)\s*=", stripped):
            continue
        lines.append(line)
    out = "\n".join(lines)
    hardened = "ffi = false\nfs_permissions = []\noffline = true\n"
    # insert right after [profile.default]
    if "[profile.default]" in out:
        out = out.replace("[profile.default]", "[profile.default]\n# --- exhibit-a sandbox hardening ---\n" + hardened, 1)
    else:
        out = "[profile.default]\n" + hardened + out
    return out + "\n"


def assert_hardened(toml_path: Path) -> None:
    text = toml_path.read_text()
    problems = []
    if not re.search(r"^ffi\s*=\s*false\s*$", text, re.M) or re.search(r"^ffi\s*=\s*true", text, re.M):
        problems.append("ffi")
    if not re.search(r"^fs_permissions\s*=\s*\[\]\s*$", text, re.M):
        problems.append("fs_permissions")
    if re.search(r"rpc_endpoints|eth_rpc_url|fork_url", text):
        problems.append("rpc")
    if problems:
        raise RuntimeError(f"refusing to run forge: {toml_path} is not hardened ({', '.join(problems)})")


# ------------------------------------------------------------------------------------------
# Workspaces


def clone_workspace(base: Path, dst: Path) -> Path:
    """Copy a built base project (everything except lib/, which is bind-mounted read-only).
    Uses reflinks where the filesystem supports them (copy-on-write), otherwise a plain copy."""
    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True)
    for item in base.iterdir():
        if item.name == "lib":
            (dst / "lib").mkdir()
            continue
        if item.is_dir():
            os.system(f"cp -a --reflink=auto '{item}' '{dst / item.name}'")
        else:
            shutil.copy2(item, dst / item.name)
    return dst


def lane_cache(workspace: Path, dst: Path) -> Path:
    """Private writable copy of forge's cache dir for one read-only test run."""
    if dst.exists():
        shutil.rmtree(dst)
    shutil.copytree(workspace / "cache", dst)
    return dst
