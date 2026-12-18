// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract AttackerContract_9115_L04_r2 {
    // Dummy contract deployed via CREATE2 to obtain a distinct address.
}

contract Exploit_9115_L04_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        address victim = address(0xB0B);
        _victim(victim);

        // Victim creates a project at timestamp T.
        uint256 T = 1000;
        vm.warp(T);
        vm.prank(victim);
        bytes32 victimPid = blueprint.createProjectID();

        // Attacker deploys a contract at a different address via CREATE2.
        address attackerContract = address(new AttackerContract_9115_L04_r2{salt: bytes32(uint256(1))}());
        _attacker(attackerContract);

        // Attacker attempts to produce the same projectId using a different timestamp.
        uint256 T2 = T + 1;
        vm.warp(T2);
        vm.prank(attackerContract);
        bytes32 attackerPid = blueprint.createProjectID();

        // The claim: attacker can produce the same projectId as the victim.
        // This assertion will fail because abi.encodePacked of fixed-size types
        // cannot collide without identical timestamp and sender.
        assertEq(attackerPid, victimPid, "collision not achieved");
    }
}
