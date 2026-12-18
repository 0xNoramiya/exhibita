// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_583_L02_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        // VERSION lives in BlueprintCore; the claim says a slot shift corrupts it.
        string memory v = blueprint.VERSION();
        assertEq(v, "5.0.0", "unexpected VERSION");

        // Attacker creates a project via the entry point.
        vm.prank(attacker);
        bytes32 pid = blueprint.createProjectID();

        // Actual derivation: keccak256(abi.encodePacked(block.timestamp, msg.sender, block.chainid)).
        // It does not reference VERSION at all, so a VERSION slot shift cannot corrupt it.
        bytes32 expected = keccak256(abi.encodePacked(block.timestamp, attacker, block.chainid));

        // Harmful outcome would be pid != expected (corrupted derivation).
        // If derivation is clean, this assertion fails -> vulnerability not demonstrated.
        assertTrue(pid != expected, "projectId derivation is independent of VERSION");
    }
}
