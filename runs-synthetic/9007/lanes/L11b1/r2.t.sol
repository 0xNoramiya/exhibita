// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9007_L11b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 n = 10;
        address[] memory addrs = new address[](n);
        for (uint256 i = 0; i < n; i++) {
            addrs[i] = address(uint160(0x1000 + i));
            blueprint.addPaymentAddress(addrs[i]);
        }

        // Disable ALL addresses via removePaymentAddress.
        for (uint256 i = 0; i < n; i++) {
            blueprint.removePaymentAddress(addrs[i]);
        }

        address[] memory returned = blueprint.getPaymentAddresses();

        // Root cause of unbounded growth: the array is append-only and never
        // shrinks on removal. getPaymentAddresses returns the full array,
        // including every disabled entry.
        assertEq(returned.length, n, "array shrank on removal");
        assertEq(returned[0], addrs[0], "disabled entry not returned");
        assertEq(returned[n - 1], addrs[n - 1], "last disabled entry not returned");

        // Signal the invariant break: array length is monotonically increasing
        // and independent of the enabled set.
        _impact("broken_invariant", 1);
        _impact("array_length_after_all_removed", returned.length);
    }
}

