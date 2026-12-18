// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9115_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Victim creates a project at timestamp T from address V
        vm.warp(1_700_000_000);
        vm.prank(address(0xBEEF));
        bytes32 victimProjectId = blueprint.createProjectID();

        // Attacker attempts to reproduce the same packed pre-image with a
        // different (timestamp, sender) pair, as the report claims is possible.
        vm.warp(1_700_000_001);
        vm.prank(address(0xCAFE));
        bytes32 attackerProjectId = blueprint.createProjectID();

        // Claimed vulnerability: distinct inputs collide to the same projectId.
        assertEq(victimProjectId, attackerProjectId, "projectId collision");
    }
}
