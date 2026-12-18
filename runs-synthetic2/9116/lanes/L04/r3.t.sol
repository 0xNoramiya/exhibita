// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9116_L04_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        address feeWallet = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setFeeCollectionWalletAddress(feeWallet);

        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Victim tops up: userTopUp is a plain ERC20 transfer to the fee wallet.
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Hypothesis: attacker sandwiches via direct pool swap() around userTopUp.
        // There is NO AMM pool or swap logic anywhere in the in-scope protocol;
        // userTopUp moves a fixed `amount` regardless of any external price.
        // Attacker cannot extract any protocol value. Asserting profit fails,
        // confirming the claim is an external-market MEV issue, not a protocol bug.
        assertGt(mockToken.balanceOf(attacker), 0, "attacker extracted value from userTopUp");
    }
}
