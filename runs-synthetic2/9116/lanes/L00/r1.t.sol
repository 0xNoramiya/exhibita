// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9116_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Owner whitelists the payment token (normal admin setup)
        blueprint.addPaymentAddress(address(mockToken));

        // Victim funds and approves the protocol for normal top-up use
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Attacker funds and approves so it can make real protocol calls
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), 1000e18);

        // Victim tops up
        uint256 victimBefore = mockToken.balanceOf(victim);
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);
        uint256 victimAfter = mockToken.balanceOf(victim);

        // Attacker attempts to extract value from the victim via protocol calls
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Assert victim suffered extra loss beyond the top-up amount.
        // The protocol has no AMM/price/slippage path, so no such loss exists.
        assertGt(victimBefore - victimAfter, 100e18, "no extra loss from attacker");
    }
}
