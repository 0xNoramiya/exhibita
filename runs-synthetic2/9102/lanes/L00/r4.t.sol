// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9102_L00_r4 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        // Admin configures payment token and costs
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker has 200e18 (flash loan + own funds), approves, and tops up 100e18
        mockToken.mint(ATTACKER, 200e18);
        vm.startPrank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), 100e18);
        vm.stopPrank();

        // After topUp: balance 100e18, userTopUpMp 100e18
        assertEq(mockToken.balanceOf(ATTACKER), 100e18);
        assertEq(blueprint.userTopUpMp(ATTACKER, address(mockToken)), 100e18);

        // Claimed bypass: create agent using inflated userTopUpMp credit without paying.
        // If the vulnerability existed, userTopUpMp would cover the 100e18 fee and
        // attacker's balance would remain 100e18.
        bytes32 pid = keccak256("attacker-project");
        vm.prank(ATTACKER);
        blueprint.createAgentWithToken(
            pid, "proposal", address(0), "https://server", address(mockToken)
        );

        // Harmful outcome assertion: attacker should still hold 100e18 if topUp credit covered fee.
        // In reality payWithERC20 pulls another 100e18, so balance is 0 -> assertion FAILS,
        // proving userTopUpMp is never consulted for fee payment.
        assertEq(mockToken.balanceOf(ATTACKER), 100e18, "topUp credit did not cover fee");
    }
}
