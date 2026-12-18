// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9103_L02_r1 is ExhibitHarness {
    address internal attacker = address(0xA11CE1);
    address internal victim = address(0xB0B);

    function exploit() internal override {
        _impact("token_decimals", 18);

        _setup();

        uint256 X = 1000e18;
        uint256 V = 500e18;

        // Step 1: attacker is first depositor with 1 wei
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        // Step 2: attacker directly transfers X to fee collection wallet
        vm.prank(attacker);
        mockToken.transfer(blueprint.feeCollectionWalletAddress(), X);

        // Step 3: victim deposits V
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), V);

        // Falsification: userTopUpMp is amount-denominated, not share-denominated
        uint256 attackerCredit = blueprint.userTopUpMp(attacker, address(mockToken));
        uint256 victimCredit = blueprint.userTopUpMp(victim, address(mockToken));

        assertEq(attackerCredit, 1, "attacker credit should be exactly 1 wei, not inflated");
        assertEq(victimCredit, V, "victim credit should equal V");
        assertLt(attackerCredit, V, "attacker cannot claim victim deposit");
    }

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        uint256 X = 1000e18;
        uint256 V = 500e18;
        mockToken.mint(attacker, X + 1);
        mockToken.mint(victim, V);

        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }
}
