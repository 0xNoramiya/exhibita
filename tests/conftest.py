import asyncio
from pathlib import Path

import pytest

from exhibit import contests, env, runner, sandbox

BASE_PREFER = ["BlueprintV5", "BlueprintCore", "Blueprint", "Payment", "EIP712"]


@pytest.fixture(scope="session")
def crestal():
    return contests.get("crestal")


@pytest.fixture(scope="session")
def base(crestal):
    return asyncio.run(env.prepare_base(crestal))


@pytest.fixture(scope="session")
def lib(crestal):
    return env.lib_dir(crestal)


@pytest.fixture()
def workspace(base, tmp_path) -> Path:
    return sandbox.clone_workspace(base, tmp_path / "ws")


@pytest.fixture(scope="session")
def abi(base):
    return runner.AbiIndex.build(base / "out", BASE_PREFER)
