// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "forge-std/Vm.sol";

contract Exploit_273_L07b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        address user = address(0xBEEF);
        _attacker(user);

        bytes32 pid = keccak256("proposal-lane-l09");
        string memory recParam = "base64RecParam";
        string memory serverURL = "serverURL";

        vm.recordLogs();
        vm.prank(user);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(pid, recParam, serverURL);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        bytes32 publicTopic = keccak256("RequestProposal(bytes32,address,bytes32,string,string)");
        bytes32 privateTopic = keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");

        bool sawPublic = false;
        bool sawPrivate = false;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics.length > 0) {
                if (logs[i].topics[0] == publicTopic) sawPublic = true;
                if (logs[i].topics[0] == privateTopic) sawPrivate = true;
            }
        }

        // Claimed harm: createCommonProposalRequest hardcodes dummyAddress as
        // solverAddress, so no private proposal request can be created and
        // RequestPrivateProposal is never emitted.
        assertTrue(sawPublic, "public proposal event should be emitted");
        assertFalse(sawPrivate, "private proposal event must NOT be emitted (hardcoded dummyAddress)");

        // No solver was designated for the proposal request.
        (address proposedSolver,,) = blueprint.getProjectInfo(pid);
        assertEq(proposedSolver, address(0), "no solver should be designated for proposal request");
        assertEq(blueprint.getLatestProposalRequestID(user), reqId, "latest proposal id mismatch");
    }
}
