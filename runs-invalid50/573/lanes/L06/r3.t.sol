// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L06_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        bytes32 projectA = keccak256("projectA");
        bytes32 projectB = keccak256("projectB");

        (bytes32 reqA, bytes32 reqB) = _submitProposals(user, projectA, projectB);

        // latestProposalRequestID is overwritten by the second request
        assertEq(blueprint.getLatestProposalRequestID(user), reqB, "latest not overwritten");
        assertTrue(reqA != reqB, "request IDs should differ");

        // Historical request ID for project A is not retrievable via getProjectInfo
        // because hasProjectNew requires projects[projectId].id == 0, so it reverts.
        vm.expectRevert("projectId does not exist");
        blueprint.getProjectInfo(projectA);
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
