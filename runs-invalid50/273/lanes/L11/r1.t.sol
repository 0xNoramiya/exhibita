// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_273_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xBEEF);
        bytes32 projectId = bytes32(uint256(1));
        string memory base64RecParam = "recParam";
        string memory serverURL = "https://example.com";

        uint256 totalBefore = blueprint.totalProposalRequest();

        vm.recordLogs();

        vm.prank(user);
        bytes32 requestID = blueprint.createProjectIDAndProposalRequest(projectId, base64RecParam, serverURL);

        Vm.Log[] memory logs = vm.getRecordedLogs();

        bytes32 requestProposalSig = keccak256("RequestProposal(bytes32,address,bytes32,string,string)");
        bytes32 requestPrivateProposalSig =
            keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");

        bool requestProposalEmitted = false;
        bool requestPrivateProposalEmitted = false;

        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == requestProposalSig) {
                requestProposalEmitted = true;
            }
            if (logs[i].topics[0] == requestPrivateProposalSig) {
                requestPrivateProposalEmitted = true;
            }
        }

        // The vulnerability: RequestPrivateProposal is never emitted
        // and no solver is assigned (private proposal requests cannot be created)
        assertTrue(requestProposalEmitted, "RequestProposal not emitted");
        assertFalse(requestPrivateProposalEmitted, "RequestPrivateProposal should not be emitted");

        // Check latest proposal request ID
        assertEq(blueprint.getLatestProposalRequestID(user), requestID, "Latest proposal request ID mismatch");

        // Check total proposal requests incremented
        assertEq(blueprint.totalProposalRequest(), totalBefore + 1, "Total proposal requests not incremented");

        // The only observable effect is event incompleteness
        // No state corruption or unauthorized solver assignment
    }
}
