// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L02_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        bytes32 adminRole = launch.DEFAULT_ADMIN_ROLE();
        bytes32 withdrawalRole = launch.WITHDRAWAL_ROLE();
        address secondAdmin = address(0xB0B);

        // Step 1: admin can mint another DEFAULT_ADMIN_ROLE member.
        vm.startPrank(admin.addr);
        launch.grantRole(adminRole, secondAdmin);
        vm.stopPrank();
        assertTrue(launch.hasRole(adminRole, secondAdmin), "second admin not granted");

        // Step 2: the newly minted admin still cannot grant WITHDRAWAL_ROLE,
        // because WITHDRAWAL_ROLE is its own role admin (self-membership required).
        vm.startPrank(secondAdmin);
        vm.expectRevert();
        launch.grantRole(withdrawalRole, secondAdmin);
        vm.stopPrank();

        // Harmful outcome: withdrawal role remains unrecoverable by admin.
        assertFalse(launch.hasRole(withdrawalRole, secondAdmin), "withdrawal role unexpectedly granted");
    }
}

