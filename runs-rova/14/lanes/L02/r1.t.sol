// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address secondAdmin = address(0xB0B);

        // Step 1: admin can mint another DEFAULT_ADMIN_ROLE member.
        vm.prank(admin.addr);
        launch.grantRole(launch.DEFAULT_ADMIN_ROLE(), secondAdmin);
        assertTrue(
            launch.hasRole(launch.DEFAULT_ADMIN_ROLE(), secondAdmin),
            "second admin not granted"
        );

        // Step 2: the newly minted admin still cannot grant WITHDRAWAL_ROLE,
        // because WITHDRAWAL_ROLE is its own role admin (self-membership required).
        vm.prank(secondAdmin);
        vm.expectRevert();
        launch.grantRole(launch.WITHDRAWAL_ROLE(), secondAdmin);

        // Harmful outcome: withdrawal role remains unrecoverable by admin.
        assertFalse(
            launch.hasRole(launch.WITHDRAWAL_ROLE(), secondAdmin),
            "withdrawal role unexpectedly granted"
        );
    }
}
