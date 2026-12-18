// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_583_L07_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Owner (trusted admin) performs a legitimate call.
        address newFeeWallet = address(0xBEEF);
        blueprint.setFeeCollectionWalletAddress(newFeeWallet);

        // Read back the fee wallet and VERSION to detect any storage collision
        // caused by a BlueprintCore upgrade that added a state variable.
        address actualFeeWallet = blueprint.feeCollectionWalletAddress();
        string memory version = blueprint.VERSION();
        require(bytes(version).length > 0, "version empty");

        // Harmful outcome: the owner's legitimate call corrupted the fee wallet
        // slot because a newly added BlueprintCore variable overlapped it.
        // Assert the harmful outcome so the test FAILS when no collision exists.
        assertTrue(
            actualFeeWallet != newFeeWallet,
            "no storage collision - vulnerability not present in current layout"
        );
    }
}
