// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_220_L08_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: whitelisted victim with an NFT at boundary tokenId
        uint256 pk = 0xA11CE;
        address victim = vm.addr(pk);
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        uint256 tokenId = type(uint256).max;
        nft.mint(victim, tokenId);
        blueprint.addWhitelistAddress(victim);

        // Victim signs a deployment request for a nonzero projectId
        string memory base64Proposal = "proposal";
        string memory serverURL = "app.crestal.network";
        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, base64Proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        // Claim: withSig flow is DoS'd by Biconomy due to block.timestamp.
        // Assert it reverts; if it succeeds, the claim is false.
        vm.expectRevert();
        blueprint.createAgentWithWhitelistUsersWithSig(
            projectId,
            base64Proposal,
            address(0),
            serverURL,
            tokenId,
            signature
        );
    }
}
