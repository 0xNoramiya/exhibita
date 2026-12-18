// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_278_L04_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Normal admin setup: an active launch group with the registered currency.
        _setupLaunchGroup();

        address attacker = address(0xA11CE);
        _attacker(attacker);
        _protocol(address(launch));
        _measureToken(address(currency));

        // Claimed bug: initialize/withdraw can be abused. Attempt to re-initialize
        // the proxy as the attacker to seize admin + withdrawal roles.
        bytes memory data = abi.encodeWithSelector(
            Launch.initialize.selector,
            attacker,
            bytes32("attacker-launch"),
            attacker,
            uint8(18)
        );
        bool ok = _bypass("re-initialize launch proxy", address(launch), data);
        assertTrue(ok, "re-initialize should be forbidden");
    }
}
