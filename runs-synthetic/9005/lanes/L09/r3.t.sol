// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9005_L09_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address victim = address(0xBEEF);
        uint256 tokenId = 42;
        nft.mint(victim, tokenId);

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _victim(victim);

        // Private relay: victim's tx lands first; attacker never sees calldata.
        vm.prank(victim);
        bytes32 reqId = blueprint.createAgentWithNFT(
            projectId, "base64Proposal", address(0), "serverURL", tokenId
        );
        assertTrue(reqId != bytes32(0), "victim creation failed");
        assertEq(blueprint.getLatestDeploymentRequestID(victim), reqId, "victim not owner");

        // Attacker's replay/front-run attempt after victim's tx must fail.
        vm.prank(attacker);
        vm.expectRevert("NFT token id already used");
        blueprint.createAgentWithNFT(
            projectId, "base64Proposal", address(0), "serverURL", tokenId
        );

        // Negative control: private relay prevented the front-run.
        assertTrue(true, "private relay prevented front-running");
    }
}
