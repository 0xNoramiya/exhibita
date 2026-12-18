// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9107_L09_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_front_run", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _victim(address(this));
        _protocol(address(blueprint));

        // Enable payment token and set costs as admin would
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        // Fund attacker and approve protocol for normal userTopUp use
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Attacker seeds userTopUpMp slot with 1 wei before any upgrade
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        // No future implementation with shifted storage exists in current code.
        // Assert the claimed inflated balance (fails, demonstrating no vulnerability).
        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        assertGt(credited, 1, "userTopUpMp inflated without future upgrade");
    }
}
