// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_442_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);
        _victim(victim);
        _attacker(attacker);

        mockToken.mint(victim, 1000e18);

        // Victim has NOT approved the protocol/Payment contract.
        assertEq(mockToken.allowance(victim, address(blueprint)), 0, "victim unexpectedly has allowance");

        // Attacker attempts to pull victim's tokens using the missing allowance.
        vm.prank(attacker);
        vm.expectRevert();
        blueprint.payWithERC20(address(mockToken), 1, victim, attacker);

        // Negative control: no allowance means no theft.
        assertEq(mockToken.balanceOf(attacker), 0, "attacker stole tokens without allowance");
    }
}
