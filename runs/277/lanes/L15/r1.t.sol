// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_277_L15_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        mockToken.mint(victim, 1000e18);

        // Fresh victim has never approved the Payment/Blueprint contract.
        assertEq(mockToken.allowance(victim, address(blueprint)), 0, "victim unexpectedly approved");

        vm.startPrank(attacker);
        vm.expectRevert("ERC20: transfer amount exceeds allowance");
        blueprint.payWithERC20(address(mockToken), 100e18, victim, attacker);
        vm.stopPrank();

        // No funds moved; the allowance precondition is real.
        assertEq(mockToken.balanceOf(victim), 1000e18, "victim balance changed");
        assertEq(mockToken.balanceOf(attacker), 0, "attacker gained tokens");
    }
}
