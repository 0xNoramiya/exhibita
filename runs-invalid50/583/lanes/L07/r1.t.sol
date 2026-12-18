// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_583_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Owner (trusted admin) performs legitimate call
        address newFeeWallet = address(0xBEEF);
        blueprint.setFeeCollectionWalletAddress(newFeeWallet);

        // Read back both the fee wallet and VERSION to detect any storage collision
        address actualFeeWallet = blueprint.feeCollectionWalletAddress();
        string memory version = blueprint.VERSION();
        require(bytes(version).length > 0, "version empty");

        // If a BlueprintCore upgrade had added a state variable colliding with the
        // child's fee-collection slot, the owner's legitimate call would corrupt it.
        // Assert the harmful outcome so the test FAILS when no collision exists.
        assertTrue(
            actualFeeWallet != newFeeWallet,
            "no storage collision - vulnerability not present in current layout"
        );
    }
}
