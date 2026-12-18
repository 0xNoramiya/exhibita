// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_220_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        nft.mint(signer, 1);

        bytes32 projId = bytes32(0);
        string memory proposal = "base64Proposal";
        string memory url = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(projId, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Claim: withSig flow is DoS'd because block.timestamp is used during
        // validation. On-chain, block.timestamp is a normal opcode and the
        // callData executes in the execution phase, so this should succeed.
        bool ok;
        vm.prank(signer);
        try blueprint.createAgentWithSigWithNFT(projId, proposal, address(0), url, sig, 1) returns (bytes32) {
            ok = true;
        } catch {
            ok = false;
        }

        // Assert the claimed DoS: the call must revert. If it succeeds, the
        // claim is false and this assertion fails.
        assertFalse(ok, "withSig flow succeeded; no on-chain DoS");
    }
}
