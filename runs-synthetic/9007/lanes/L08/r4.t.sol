// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9007_L08_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address tokenA = address(0x1111);
        address tokenB = address(0x2222);

        // Owner registers payment tokens (normal operation)
        blueprint.addPaymentAddress(tokenA);
        blueprint.addPaymentAddress(tokenB);
        uint256 lenBefore = blueprint.getPaymentAddresses().length;

        // Owner removes deprecated tokenA
        blueprint.removePaymentAddress(tokenA);
        uint256 lenAfter = blueprint.getPaymentAddresses().length;

        // Root cause: removePaymentAddress never shrinks the array
        assertEq(lenAfter, lenBefore, "array shrank on remove");
        assertFalse(blueprint.paymentAddressEnableMp(tokenA), "tokenA still enabled");

        // Disabled token remains enumerable via getPaymentAddresses
        address[] memory addrs = blueprint.getPaymentAddresses();
        bool found = false;
        for (uint256 i = 0; i < addrs.length; i++) {
            if (addrs[i] == tokenA) { found = true; break; }
        }
        assertTrue(found, "disabled token not in array");

        // Duplicates allowed: re-adding tokenA appends again (unbounded growth)
        blueprint.addPaymentAddress(tokenA);
        uint256 lenDup = blueprint.getPaymentAddresses().length;
        assertEq(lenDup, lenAfter + 1, "duplicate not appended");
    }
}
