// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L05_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupGroup();

        // Admin holds DEFAULT_ADMIN_ROLE but is not a WITHDRAWAL_ROLE member.
        assertTrue(launch.hasRole(launch.DEFAULT_ADMIN_ROLE(), admin.addr), "admin not default admin");
        assertFalse(launch.hasRole(launch.WITHDRAWAL_ROLE(), admin.addr), "admin already withdrawal");

        // Recovery attempt 1: grantRole(WITHDRAWAL_ROLE, admin) reverts because
        // WITHDRAWAL_ROLE's role admin is itself, not DEFAULT_ADMIN_ROLE.
        vm.prank(admin.addr);
        (bool okGrant,) = address(launch).call(
            abi.encodeWithSelector(launch.grantRole.selector, launch.WITHDRAWAL_ROLE(), admin.addr)
        );
        assertFalse(okGrant, "admin recovered withdrawal role via grantRole");

        // Recovery attempt 2: setWithdrawalAddress(admin) reverts (onlyRole WITHDRAWAL_ROLE).
        vm.prank(admin.addr);
        (bool okSet,) = address(launch).call(
            abi.encodeWithSelector(launch.setWithdrawalAddress.selector, admin.addr)
        );
        assertFalse(okSet, "admin recovered withdrawal address via setWithdrawalAddress");
    }

    function _setupGroup() private {
        CurrencyConfig memory cfg = CurrencyConfig({tokenPriceBps: 1e18, isEnabled: true});
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * 1e18,
            minTokenAmountPerUser: 500 * 1e18,
            maxTokenAmountPerUser: 3000 * 1e18,
            status: LaunchGroupStatus.ACTIVE
        });
        vm.prank(manager);
        launch.createLaunchGroup(testLaunchGroupId, address(currency), cfg, settings);
    }
}
