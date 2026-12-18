// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_220_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        bytes32 pid = bytes32(0);
        string memory rec = "base64RecParam";
        string memory url = "https://example.com";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // The claim is that Biconomy's bundler rejects this UserOperation because
        // block.timestamp appears in the execution path. On-chain, the call itself
        // must succeed; there is no on-chain DoS. Asserting a revert therefore
        // fails, rejecting the claim.
        vm.prank(signer);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequestWithSig(bytes32,string,string,bytes)",
                pid, rec, url, sig
            )
        );
        assertFalse(ok, "withSig should be DoS'd per claim");
    }
}

