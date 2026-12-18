// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_444_L01_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address victim = address(0xBEEF);
        _victim(victim);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // Admin enables mockToken as a payment token.
        blueprint.addPaymentAddress(address(mockToken));

        // Closest realistic variant: fee collection wallet is the blueprint contract
        // itself, so topped-up tokens accumulate inside the contract.
        blueprint.setFeeCollectionWalletAddress(address(blueprint));

        // Victim gets tokens and approves the protocol for normal top-up use.
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Victim performs a normal userTopUp.
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Claim: tokens are stranded in the blueprint contract with no exit path.
        uint256 locked = mockToken.balanceOf(address(blueprint));
        assertGt(locked, 0, "tokens are not locked in the contract");
    }
}

