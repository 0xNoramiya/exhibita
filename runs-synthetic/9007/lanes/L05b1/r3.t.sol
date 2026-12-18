// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9007_L05b1_r3 is ExhibitHarness {
    uint256 constant CHURN = 100;

    function _churn() private {
        for (uint256 i = 0; i < CHURN; i++) {
            address p = address(uint160(0x1000 + i));
            blueprint.addPaymentAddress(p);
            blueprint.removePaymentAddress(p);
        }
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("broken_invariant", 1);

        uint256 beforeLen = blueprint.getPaymentAddresses().length;

        // Owner churn: add then remove distinct addresses. removePaymentAddress
        // only flips paymentAddressEnableMp and never shrinks the append-only array.
        _churn();

        uint256 afterLen = blueprint.getPaymentAddresses().length;

        // Invariant break: array length grows monotonically on add/remove churn,
        // so enumeration is unbounded and retains disabled entries forever.
        assertEq(afterLen, beforeLen + CHURN, "array did not grow monotonically on add/remove churn");

        address[] memory list = blueprint.getPaymentAddresses();
        address last = address(uint160(0x1000 + CHURN - 1));

        // The removed address is still retained in the enumeration array...
        assertEq(list[beforeLen + CHURN - 1], last, "removed address not retained");
        // ...even though it is disabled, so getPaymentAddresses() reports stale entries.
        assertFalse(blueprint.paymentAddressEnableMp(last), "removed address should be disabled");
    }
}
