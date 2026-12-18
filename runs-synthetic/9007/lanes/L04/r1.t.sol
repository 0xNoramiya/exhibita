// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9007_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        uint256 n = 10;
        address[] memory addrs = new address[](n);
        for (uint256 i = 0; i < n; i++) {
            addrs[i] = address(uint160(0x1000 + i));
            blueprint.addPaymentAddress(addrs[i]);
        }

        // Disable most addresses; array should still retain them.
        for (uint256 i = 0; i < n - 2; i++) {
            blueprint.removePaymentAddress(addrs[i]);
        }

        address[] memory returned = blueprint.getPaymentAddresses();

        // Premise: getPaymentAddresses returns the full append-only array,
        // including entries disabled via removePaymentAddress.
        assertEq(returned.length, n, "getPaymentAddresses filtered disabled entries");
        assertEq(returned[0], addrs[0], "disabled entry not returned");
    }
}
