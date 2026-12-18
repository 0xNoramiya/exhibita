// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9012_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Claim: setFeeCollectionWalletAddress lacks zero-address validation.
        // Attempt to set the fee collection wallet to address(0) as owner.
        // If the claim were true, this call would succeed and brick paid flows.
        bool ok = _bypass(
            "setFeeCollectionWalletZero",
            address(blueprint),
            abi.encodeWithSignature("setFeeCollectionWalletAddress(address)", address(0))
        );
        assertTrue(ok, "setFeeCollectionWalletAddress(0) should succeed if vulnerable");
    }
}
