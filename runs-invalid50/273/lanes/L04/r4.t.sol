// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L04_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        // Boundary: empty params must revert (no accidental private branch)
        vm.prank(attacker);
        (bool okEmpty,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequest(bytes32,string,string)", projectId, "", ""
            )
        );
        assertFalse(okEmpty, "empty params should revert");

        // Valid params: only RequestProposal emitted, never RequestPrivateProposal
        vm.recordLogs();
        vm.prank(attacker);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(projectId, "base64RecParam", "serverURL");
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertTrue(reqId != bytes32(0), "requestID should be non-zero");

        bytes32 proposalSig = keccak256("RequestProposal(bytes32,address,bytes32,string,string)");
        bytes32 privateSig = keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");

        bool sawProposal = false;
        bool sawPrivate = false;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == proposalSig) sawProposal = true;
            if (logs[i].topics[0] == privateSig) sawPrivate = true;
        }

        assertTrue(sawProposal, "RequestProposal should be emitted");
        assertFalse(sawPrivate, "RequestPrivateProposal should not be emitted");

        // Invariant broken: no public entry point can create a private proposal request.
        // createCommonProposalRequest hardcodes dummyAddress as solverAddress, so
        // proposalRequest always takes the public branch and RequestPrivateProposal is dead code.
    }
}
