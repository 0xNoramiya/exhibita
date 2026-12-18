// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        bytes32 projectA = keccak256("projectA");
        bytes32 projectB = keccak256("projectB");

        _submitProposals(user, projectA, projectB);

        (bytes32 reqA, bytes32 reqB) = _getProposalIds(projectA, projectB);

        // Claimed harm: historical proposal request IDs are lost after a second request.
        // If getProjectInfo still returns them, the claim is overstated and this fails.
        assertEq(reqA, bytes32(0), "historical proposal request ID still retrievable");
        assertEq(reqB, bytes32(0), "historical proposal request ID still retrievable");
    }

    function _submitProposals(address user, bytes32 projectA, bytes32 projectB) private {
        vm.startPrank(user);
        blueprint.createProjectIDAndProposalRequest(projectA, "base64A", "serverA");
        blueprint.createProjectIDAndProposalRequest(projectB, "base64B", "serverB");
        vm.stopPrank();
    }

    function _getProposalIds(bytes32 projectA, bytes32 projectB)
        private
        view
        returns (bytes32 reqA, bytes32 reqB)
    {
        (, reqA, ) = blueprint.getProjectInfo(projectA);
        (, reqB, ) = blueprint.getProjectInfo(projectB);
    }
}
