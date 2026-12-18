// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L02b1b2b3_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        // The claimed harm is a broken invariant: no public entry point can ever
        // route a proposal request through the private branch, so
        // RequestPrivateProposal is unreachable.
        _impact("broken_invariant_private_proposal", 1);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        // Boundary: empty params must revert (no accidental private branch).
        vm.prank(attacker);
        (bool okEmpty,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequest(bytes32,string,string)", projectId, "", ""
            )
        );
        assertFalse(okEmpty, "empty params should revert");

        // Valid call: only RequestProposal emitted, never RequestPrivateProposal.
        vm.recordLogs();
        vm.prank(attacker);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(projectId, "base64RecParam", "serverURL");
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertTrue(reqId != bytes32(0), "requestID should be non-zero");
        assertEq(blueprint.getLatestUserProjectID(attacker), projectId, "latest project ID mismatch");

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
    }
}
