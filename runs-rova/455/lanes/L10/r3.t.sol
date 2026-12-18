// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../Launch.Participate.t.sol";
import "../../src/Types.sol";

contract Exploit_455_L10_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupLaunchGroup();

        bytes32[] memory ids = new bytes32[](2);
        ids[0] = testLaunchParticipationId;
        ids[1] = keccak256("loser");

        address[] memory users = new address[](2);
        users[0] = user1;
        users[1] = user2;

        ParticipationRequest[] memory reqs = _setupParticipations(ids, users);

        _finalizeWinner(ids[0]);

        // Assumption check: finalizeWinners does NOT move the group to COMPLETED.
        assertEq(uint256(launch.getLaunchGroupStatus(testLaunchGroupId)), uint256(LaunchGroupStatus.ACTIVE));

        // Therefore claimRefund (requires COMPLETED) must revert for the loser.
        bool okClaim = _tryClaimRefund(ids[1], reqs[1].userId, user2);
        assertFalse(okClaim, "claimRefund unexpectedly succeeded after finalizeWinners");

        // batchRefund (requires COMPLETED) must also revert.
        bool okBatch = _tryBatchRefund(ids[1]);
        assertFalse(okBatch, "batchRefund unexpectedly succeeded after finalizeWinners");

        // The stale-accounting path cannot be reached through finalizeWinners alone.
        // Even after the manager moves the group to COMPLETED, the winner is finalized
        // and cannot be refunded, so withdrawable <= balance remains true.
        _setCompleted();
        bool okClaim2 = _tryClaimRefund(ids[1], reqs[1].userId, user2);
        assertTrue(okClaim2, "loser refund should succeed once COMPLETED");

        uint256 withdrawable = launch.getWithdrawableAmountByCurrency(address(currency));
        uint256 balance = currency.balanceOf(address(launch));
        assertLe(withdrawable, balance, "withdrawable exceeds balance");
    }

    function _finalizeWinner(bytes32 winnerId) private {
        bytes32[] memory winners = new bytes32[](1);
        winners[0] = winnerId;
        vm.prank(operator);
        launch.finalizeWinners(testLaunchGroupId, winners);
    }

    function _setCompleted() private {
        vm.prank(manager);
        launch.setLaunchGroupStatus(testLaunchGroupId, LaunchGroupStatus.COMPLETED);
    }

    function _tryClaimRefund(bytes32 participationId, bytes32 userId, address user) private returns (bool) {
        ClaimRefundRequest memory claim = ClaimRefundRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: participationId,
            userId: userId,
            userAddress: user,
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(claim));
        vm.prank(user);
        (bool ok,) = address(launch).call(abi.encodeWithSelector(Launch.claimRefund.selector, claim, sig));
        return ok;
    }

    function _tryBatchRefund(bytes32 participationId) private returns (bool) {
        bytes32[] memory arr = new bytes32[](1);
        arr[0] = participationId;
        vm.prank(operator);
        (bool ok,) = address(launch).call(
            abi.encodeWithSelector(Launch.batchRefund.selector, testLaunchGroupId, arr)
        );
        return ok;
    }
}
