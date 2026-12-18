// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_607_L00_r5 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _attacker(admin.addr);
        _victim(user1);
        _protocol(address(launch));
        _measureToken(address(currency));

        _setupFinalizesGroup();
        _participate();
        _completeGroup();
        _grantWithdrawalToAdmin();
        _pauseProtocol();
        _attemptWithdraw();
    }

    function _setupFinalizesGroup() private {
        CurrencyConfig memory currencyConfig =
            CurrencyConfig({tokenPriceBps: 1 * 10 ** currency.decimals(), isEnabled: true});
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * 10 ** launch.tokenDecimals(),
            minTokenAmountPerUser: 500 * 10 ** launch.tokenDecimals(),
            maxTokenAmountPerUser: 3000 * 10 ** launch.tokenDecimals(),
            status: LaunchGroupStatus.PENDING
        });
        vm.startPrank(manager);
        launch.createLaunchGroup(testLaunchGroupId, address(currency), currencyConfig, settings);
        settings.finalizesAtParticipation = true;
        settings.status = LaunchGroupStatus.ACTIVE;
        launch.setLaunchGroupSettings(testLaunchGroupId, settings);
        vm.stopPrank();
    }

    function _participate() private {
        ParticipationRequest memory request = _createParticipationRequest();
        bytes memory signature = _signRequest(abi.encode(request));
        vm.startPrank(user1);
        currency.approve(
            address(launch), _getCurrencyAmount(request.launchGroupId, request.currency, request.tokenAmount)
        );
        launch.participate(request, signature);
        vm.stopPrank();
    }

    function _completeGroup() private {
        vm.startPrank(manager);
        launch.setLaunchGroupStatus(testLaunchGroupId, LaunchGroupStatus.COMPLETED);
        vm.stopPrank();
    }

    function _grantWithdrawalToAdmin() private {
        vm.startPrank(testWithdrawalAddress);
        launch.grantRole(WITHDRAWAL_ROLE, admin.addr);
        vm.stopPrank();
    }

    function _pauseProtocol() private {
        vm.startPrank(admin.addr);
        launch.pause();
        vm.stopPrank();
    }

    function _attemptWithdraw() private {
        uint256 amount = launch.getWithdrawableAmountByCurrency(address(currency));
        vm.startPrank(admin.addr);
        (bool ok,) = address(launch).call(abi.encodeWithSelector(Launch.withdraw.selector, address(currency), amount));
        vm.stopPrank();
        // The claim is false: withdraw has whenNotPaused, so it MUST revert while paused.
        assertFalse(ok, "withdraw must be blocked while paused");
    }
}
