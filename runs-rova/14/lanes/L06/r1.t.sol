// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupLaunchGroup();

        // Admin attempts to self-grant WITHDRAWAL_ROLE (should be forbidden by design)
        vm.startPrank(admin.addr);
        bool granted = _tryGrantWithdrawal(admin.addr);
        vm.stopPrank();
        assertFalse(granted, "admin unexpectedly granted WITHDRAWAL_ROLE");

        // Admin exercises all MANAGER_ROLE functions to see if any path escalates
        vm.startPrank(admin.addr);
        _tryManagerEscalation();
        vm.stopPrank();

        // Admin still cannot withdraw — harmful outcome per claim
        vm.startPrank(admin.addr);
        bool withdrawn = _tryWithdraw();
        vm.stopPrank();
        assertFalse(withdrawn, "admin unexpectedly withdrew");
    }

    function _tryGrantWithdrawal(address account) private returns (bool) {
        try launch.grantRole(launch.WITHDRAWAL_ROLE(), account) {
            return true;
        } catch {
            return false;
        }
    }

    function _tryManagerEscalation() private {
        bytes32 newGroupId = keccak256("newGroup");
        CurrencyConfig memory cfg = CurrencyConfig({tokenPriceBps: 1e18, isEnabled: true});
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * 10 ** launch.tokenDecimals(),
            minTokenAmountPerUser: 500 * 10 ** launch.tokenDecimals(),
            maxTokenAmountPerUser: 3000 * 10 ** launch.tokenDecimals(),
            status: LaunchGroupStatus.ACTIVE
        });
        try launch.createLaunchGroup(newGroupId, address(currency), cfg, settings) {} catch {}
        try launch.setLaunchGroupCurrency(testLaunchGroupId, address(currency), cfg) {} catch {}
        try launch.toggleLaunchGroupCurrencyEnabled(testLaunchGroupId, address(currency), false) {} catch {}
        try launch.toggleLaunchGroupCurrencyEnabled(testLaunchGroupId, address(currency), true) {} catch {}
        try launch.setLaunchGroupStatus(testLaunchGroupId, LaunchGroupStatus.PAUSED) {} catch {}
        try launch.setLaunchGroupStatus(testLaunchGroupId, LaunchGroupStatus.ACTIVE) {} catch {}
    }

    function _tryWithdraw() private returns (bool) {
        try launch.withdraw(address(currency), 0) {
            return true;
        } catch {
            return false;
        }
    }
}
