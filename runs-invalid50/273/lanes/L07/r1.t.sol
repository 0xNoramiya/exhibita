// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA77AC);
        _attacker(attacker);

        bytes32 pid = keccak256("private-deploy-cross-path");

        vm.recordLogs();
        vm.prank(attacker);
        blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid,
            "base64Proposal",
            workerAddress,
            "serverURL"
        );
        Vm.Log[] memory logs = vm.getRecordedLogs();

        bytes32 privateProposalTopic =
            keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");
        bool found = false;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics.length > 0 && logs[i].topics[0] == privateProposalTopic) {
                found = true;
            }
        }
        // Claim: RequestPrivateProposal is globally dead (never emitted even on the
        // private-worker deployment path). Assert the harmful outcome: absent.
        assertFalse(found, "RequestPrivateProposal was emitted");
    }
}
