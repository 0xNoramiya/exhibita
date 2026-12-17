// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_260_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // Admin enables the payment token and sets a cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100);

        // Fund victim and attacker; both approve the protocol.
        mockToken.mint(victim, 1000);
        mockToken.mint(attacker, 1000);

        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 victimBefore = mockToken.balanceOf(victim);

        // Hypothesis: userTopUp might redirect another user's approval.
        // In reality it uses msg.sender as fromAddress.
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 50);

        // Harmful outcome: victim's balance should decrease if userTopUp drains via victim approval.
        assertLt(mockToken.balanceOf(victim), victimBefore, "victim was not drained via userTopUp");
    }
}
