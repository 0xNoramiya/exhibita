// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9115_L03b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);
        _impact("cond_front_run", 1);

        address victim = address(0xB0B);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);

        // Victim creates a project at the current timestamp.
        vm.prank(victim);
        bytes32 victimProjectId = blueprint.createProjectID();

        // The claim requires the attacker to find a different (timestamp, address)
        // pair whose abi.encodePacked hash collides with the victim's projectId.
        // abi.encodePacked of fixed-size types (uint256, address, uint256) is
        // unambiguous, so no such collision exists. We attempt the attack at a
        // different timestamp and assert the claimed collision.
        vm.warp(block.timestamp + 1);
        vm.prank(attacker);
        bytes32 attackerProjectId = blueprint.createProjectID();

        // Harmful outcome claimed: attacker's projectId equals victim's projectId.
        assertEq(attackerProjectId, victimProjectId, "no hash collision in createProjectID");
    }
}
