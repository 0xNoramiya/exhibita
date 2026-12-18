import dataclasses

from exhibit import contests, env

BASE = """pragma solidity ^0.8.20;
import {Test} from "forge-std/Test.sol";
abstract contract TokenBase is Test {
    Vault public vault;
    MockERC20 public token;
    function _deposit(address who) internal { vault.deposit(who); }
}
"""

CHILD = """pragma solidity ^0.8.20;
import {TokenBase} from "./TokenBase.t.sol";
contract DepositTest is Test, TokenBase {
    function setUp() public { vault = new Vault(); token = new MockERC20(); }
    function test_deposit() public { _deposit(address(1)); }
}
contract WithdrawTest is Test, TokenBase {
    function setUp() public { vault = new Vault(); token = new MockERC20(); vault.open(); vault.fund(); }
}
"""


def test_pinned_base_test_inherits_parent_state_and_helpers(tmp_path):
    (tmp_path / "test").mkdir()
    (tmp_path / "test" / "TokenBase.t.sol").write_text(BASE)
    (tmp_path / "test" / "Vault.t.sol").write_text(CHILD)
    c = contests.Contest(name="t", code_repo="", code_commit="", judging_repo="", judging_commit="",
                         project_dir="", in_scope=("src/Vault.sol",), valid_issues={},
                         base_test="test/Vault.t.sol::DepositTest")
    bt = env.detect_base_test(c, tmp_path)
    assert bt.contract == "DepositTest"  # WithdrawTest scores higher but is not the pinned one
    assert env.contract_vars(bt) == [("Vault", "vault"), ("MockERC20", "token")]
    assert any(h.startswith("function _deposit") for h in bt.helpers)
    assert 'from "../Vault.t.sol"' in env.harness_source(bt)


def test_prompt_notes_follow_the_project_unless_the_contest_pins_them(tmp_path):
    (tmp_path / "test").mkdir()
    (tmp_path / "test" / "TokenBase.t.sol").write_text(BASE)
    (tmp_path / "test" / "Vault.t.sol").write_text(CHILD)
    (tmp_path / "src").mkdir()
    (tmp_path / "src" / "Vault.sol").write_text("// SPDX\npragma solidity ^0.8.22;\ncontract Vault {}\n")
    c = contests.Contest(name="t", code_repo="", code_commit="", judging_repo="", judging_commit="",
                         project_dir="", in_scope=("src/Vault.sol",), valid_issues={},
                         base_test="test/Vault.t.sol::DepositTest")
    notes = env.context_pack(c, tmp_path).prompt_notes
    assert notes["pragma"] == "^0.8.22"
    assert notes["imports"].startswith('"../../src/Vault.sol", the base test "../Vault.t.sol"')
    pinned = dataclasses.replace(c, prompt_notes={"imports": "pinned"})
    assert env.context_pack(pinned, tmp_path).prompt_notes["imports"] == "pinned"
