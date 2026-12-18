// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_455_L09b2_r3 is ExhibitHarness {
    bytes32 constant P1 = bytes32(uint256(0x1111));
    bytes32 constant P2 = bytes32(uint256(0x2222));

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupLaunchGroup();
        _participateTwo();
        _finalizeWinnerOnly();

        uint256 balBefore = currency.balanceOf(address(launch));
        uint256 wBefore = launch.getWithdrawableAmountByCurrency(address(currency));

        _attacker(user2);
        _claimRefundLoser();

        uint256 balAfter = currency.balanceOf(address(launch));
        uint256 wAfter = launch.getWithdrawableAmountByCurrency(address(currency));

        // Core accounting check: withdrawable must be unchanged by a refund.
        assertEq(wAfter, wBefore, "withdrawable changed after refund");
        // Strengthened measurement: exact balance delta caused by the refund.
        assertEq(balBefore - balAfter, 1000 * 10 ** 18, "unexpected refund delta");

        // Attempt operator withdraw for the pre-refund withdrawable value.
        bool ok = _tryWithdraw(wBefore);
        // If the claim were true, this would revert due to insufficient balance.
        assertFalse(ok, "withdraw succeeded despite stale accounting");
    }

    function _participateTwo() private {
        bytes32[] memory ids = new bytes32[](2);
        ids[0] = P1;
        ids[1] = P2;
        address[] memory users = new address[](2);
        users[0] = user1;
        users[1] = user2;
        _setupParticipations(ids, users);
    }

    function _finalizeWinnerOnly() private {
        bytes32[] memory winners = new bytes32[](1);
        winners[0] = P1;
        vm.prank(operator);
        launch.finalizeWinners(testLaunchGroupId, winners);

        vm.prank(manager);
        launch.setLaunchGroupStatus(testLaunchGroupId, LaunchGroupStatus.COMPLETED);
    }

    function _claimRefundLoser() private {
        ClaimRefundRequest memory req = ClaimRefundRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: P2,
            userId: bytes32(uint256(2)),
            userAddress: user2,
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.prank(user2);
        launch.claimRefund(req, sig);
    }

    function _tryWithdraw(uint256 amount) private returns (bool) {
        vm.prank(testWithdrawalAddress);
        (bool ok,) = address(launch).call(
            abi.encodeWithSelector(Launch.withdraw.selector, address(currency), amount)
        );
        return ok;
    }
}
