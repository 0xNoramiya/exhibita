// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L06_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        bytes32 projectA = keccak256("projectA");
        bytes32 projectB = keccak256("projectB");

        (bytes32 reqA, bytes32 reqB) = _submitProposals(user, projectA, projectB);

        // latestProposalRequestID is overwritten by the second request
        assertEq(blueprint.getLatestProposalRequestID(user), reqB, "latest not overwritten");
        assertTrue(reqA != reqB, "request IDs should differ");

        // Claim: historical request ID for project A is lost.
        // getProjectInfo returns (proposedSolverAddr, requestProposalID, deploymentIDs).
        // If it still returns reqA, history is recoverable and the claim is overstated.
        (, bytes32 storedReqA, ) = blueprint.getProjectInfo(projectA);
        assertTrue(storedReqA == bytes32(0), "history recoverable via getProjectInfo - claim overstated");
    }

    function _submitProposals(address user, bytes32 projectA, bytes32 projectB)
        private
        returns (bytes32 reqA, bytes32 reqB)
    {
        vm.startPrank(user);
        reqA = blueprint.createProjectIDAndProposalRequest(projectA, "base64A", "serverA");
        reqB = blueprint.createProjectIDAndProposalRequest(projectB, "base64B", "serverB");
        vm.stopPrank();
    }
}
