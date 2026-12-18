// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9116_L10_r1 is ExhibitHarness {
    address constant FEE_WALLET = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Setup: owner whitelists the payment token
        blueprint.addPaymentAddress(address(mockToken));

        // Victim already holds pre-acquired tokens and approves the protocol
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 feeBefore = mockToken.balanceOf(FEE_WALLET);

        // Attacker performs arbitrary market activity (front/back-run) - irrelevant to victim
        vm.prank(attacker);
        mockToken.mint(attacker, 500e18);

        // Victim calls userTopUp: contract only does safeTransferFrom, no swap
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Victim's token outflow is fixed at exactly the top-up amount,
        // independent of any AMM spot price or attacker ordering.
        uint256 victimAfter = mockToken.balanceOf(victim);
        uint256 feeAfter = mockToken.balanceOf(FEE_WALLET);

        assertEq(victimBefore - victimAfter, 100e18, "victim lost more than topup amount");
        assertEq(feeAfter - feeBefore, 100e18, "fee wallet received wrong amount");
        assertEq(blueprint.userTopUpMp(victim, address(mockToken)), 100e18, "credit wrong");
    }
}
