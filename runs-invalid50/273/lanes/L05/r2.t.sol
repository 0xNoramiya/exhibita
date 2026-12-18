// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L05_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        string memory bigParam = _makeString(4096, bytes1(0x41));
        string memory bigURL = _makeString(4096, bytes1(0x42));

        vm.recordLogs();
        vm.prank(attacker);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(projectId, bigParam, bigURL);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        bytes32 publicTopic = keccak256("RequestProposal(bytes32,address,bytes32,string,string)");
        bytes32 privateTopic = keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");
        bool publicEmitted;
        bool privateEmitted;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == publicTopic) publicEmitted = true;
            if (logs[i].topics[0] == privateTopic) privateEmitted = true;
        }

        // Harm: the private proposal request feature is unreachable — no public entry
        // point can ever designate a solver, so RequestPrivateProposal is never emitted.
        assertTrue(reqId != bytes32(0), "request not created");
        assertTrue(publicEmitted, "public request not emitted");
        assertFalse(privateEmitted, "private request emitted");
    }

    function _makeString(uint256 len, bytes1 ch) private pure returns (string memory) {
        bytes memory b = new bytes(len);
        for (uint256 i = 0; i < len; i++) {
            b[i] = ch;
        }
        return string(b);
    }
}
