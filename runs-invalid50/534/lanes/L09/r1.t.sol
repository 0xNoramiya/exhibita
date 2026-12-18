// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_534_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker1 = address(0xA11CE1);
        address attacker2 = address(0xA11CE2);
        _attacker(attacker1);
        _attacker(attacker2);

        // Both EOAs call createProjectID() in the same block/timestamp.
        // If projectId depended only on block.timestamp + block.chainid,
        // these would collide despite different msg.sender.
        vm.prank(attacker1);
        bytes32 id1 = blueprint.createProjectID();

        vm.prank(attacker2);
        bytes32 id2 = blueprint.createProjectID();

        // Assert collision (harmful outcome). msg.sender IS part of the hash,
        // so ids differ and this assertion fails -> no vulnerability.
        assertEq(id1, id2, "no collision: msg.sender is part of projectId hash");
    }
}
