// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L03_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        // Step 1: pre-create a project (ordering lane)
        bytes32 pid = blueprint.createProjectID();

        // Step 2: re-using the pre-created projectId must revert (newProject guard)
        (bool success,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequest(bytes32,string,string)",
                pid,
                "base64RecParam",
                "https://server.example"
            )
        );
        assertFalse(success, "Expected revert for pre-existing projectId");

        // Step 3: fresh project + proposal request, record logs
        bytes32 pid2 = keccak256("fresh-project-lane");
        vm.recordLogs();
        blueprint.createProjectIDAndProposalRequest(pid2, "base64RecParam", "https://server.example");

        Vm.Log[] memory logs = vm.getRecordedLogs();
        bytes32 privateEventSig =
            keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");
        bytes32 publicEventSig =
            keccak256("RequestProposal(bytes32,address,bytes32,string,string)");
        bool privateEmitted = false;
        bool publicEmitted = false;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics.length > 0) {
                if (logs[i].topics[0] == privateEventSig) privateEmitted = true;
                if (logs[i].topics[0] == publicEventSig) publicEmitted = true;
            }
        }

        // Path taken: public event emitted
        assertTrue(publicEmitted, "RequestProposal should be emitted");
        // Harmful outcome: private proposal request event is never emitted regardless of ordering
        assertFalse(privateEmitted, "RequestPrivateProposal should not be emitted (feature incomplete)");
    }
}
