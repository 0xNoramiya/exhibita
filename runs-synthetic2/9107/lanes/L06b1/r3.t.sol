// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9107_L06b1_r3 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xA11CE);
        _attacker(attacker);
        _victim(address(0xBEEF));
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_admin_action", 1);

        // Admin enables the payment token (normal setup).
        blueprint.addPaymentAddress(address(mockToken));

        // Attacker creates a dust entry in the accounting mapping.
        mockToken.mint(attacker, 100e18);
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), 1);
        vm.stopPrank();

        // The report's root cause is a missing __gap that only manifests after a
        // FUTURE implementation inserts a state variable before userTopUpMp. The
        // harness deploys BlueprintV5 directly (not behind a proxy), so no upgrade
        // path exists and the precondition cannot be reached through real calls.
        // Closest realistic variant: assert the claimed inflated credited balance.
        // It must fail if the bug is not real (as it does here: credited == 1).
        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        assertGt(credited, 1, "userTopUpMp balance not inflated");
    }
}
