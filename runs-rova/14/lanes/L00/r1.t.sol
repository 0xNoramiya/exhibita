// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address adminAddr = launch.hasRole(DEFAULT_ADMIN_ROLE, admin.addr) ? admin.addr : address(this);
        assertTrue(launch.hasRole(DEFAULT_ADMIN_ROLE, adminAddr), "no admin role");

        // Admin is not a member of the withdrawal role
        assertFalse(launch.hasRole(WITHDRAWAL_ROLE, adminAddr), "admin already has withdrawal role");

        // Admin attempts to recover the withdrawal role by granting it to itself.
        // Because _setRoleAdmin(WITHDRAWAL_ROLE, WITHDRAWAL_ROLE), only a withdrawal-role
        // member can grant it, so this must revert.
        vm.prank(adminAddr);
        vm.expectRevert();
        launch.grantRole(WITHDRAWAL_ROLE, adminAddr);

        // Role remains unrecoverable by the admin
        assertFalse(launch.hasRole(WITHDRAWAL_ROLE, adminAddr), "admin gained withdrawal role");
    }
}
