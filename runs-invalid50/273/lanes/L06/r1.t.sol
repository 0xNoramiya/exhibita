// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address relayer = address(0xBEEF);
        _attacker(relayer);

        bytes32 pid = bytes32(uint256(0x1234567890));
        // base64 payload embedding a chosen solver address
        string memory base64RecParam = "eyJzb2x2ZXIiOiIweGRlYWQiLCJkYXRhIjoieHl6In0=";
        string memory serverURL = "https://app.crestal.network";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, base64RecParam, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.recordLogs();
        vm.prank(relayer);
        blueprint.createProjectIDAndProposalRequestWithSig(pid, base64RecParam, serverURL, sig);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        bytes32 privateEventSig =
            keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");
        bool privateEmitted = false;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == privateEventSig) {
                privateEmitted = true;
            }
        }
        // Feature is broken: embedded solver is ignored, no private proposal event.
        // If the private-proposal feature were fixed, this would fail.
        assertFalse(privateEmitted, "RequestPrivateProposal emitted - feature works");
    }
}
