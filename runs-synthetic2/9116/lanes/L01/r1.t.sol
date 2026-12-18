// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9116_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        address feeWallet = address(0xFEE);
        blueprint.setFeeCollectionWalletAddress(feeWallet);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        // Fund victim and approve protocol for normal top-up usage
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Attacker reverse sandwich: sell payment token into an external pool (simulated)
        mockToken.mint(attacker, 500e18);
        vm.startPrank(attacker);
        mockToken.transfer(address(0xDEAD), 500e18);
        vm.stopPrank();

        // Victim tops up a fixed amount of tokens
        uint256 victimBefore = mockToken.balanceOf(victim);
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);
        uint256 victimAfter = mockToken.balanceOf(victim);

        // Attacker buys back cheaper (simulated)
        vm.startPrank(attacker);
        mockToken.transfer(address(0xDEAD), 0);
        vm.stopPrank();

        // Harmful outcome claimed by the report: victim should lose MORE than the topup
        // amount due to sandwich price impact. The protocol transfers a fixed token amount,
        // so this assertion fails, falsifying the claim for the reverse direction.
        assertGt(victimBefore - victimAfter, 100e18, "no sandwich harm: victim lost exactly topup amount");
    }
}
