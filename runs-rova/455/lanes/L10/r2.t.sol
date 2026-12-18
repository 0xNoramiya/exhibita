// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../Launch.Participate.t.sol";
import "../../src/Types.sol";

contract Exploit_455_L10_r2 is ExhibitHarness {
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

        // Hypothesis check: after finalizeWinners the group status is still ACTIVE,
        // so claimRefund (which requires COMPLETED) must revert. If it succeeds,
        // the stale-accounting path would be reachable and this assertion fails.
        bool ok = _tryRefund(ids[1], reqs[1].userId, user2);
        assertFalse(ok, "refund unexpectedly succeeded after finalizeWinners");
    }

    function _finalizeWinner(bytes32 winnerId) private {
        bytes32[] memory winners = new bytes32[](1);
        winners[0] = winnerId;
        vm.prank(operator);
        launch.finalizeWinners(testLaunchGroupId, winners);
    }

    function _tryRefund(bytes32 participationId, bytes32 userId, address user) private returns (bool) {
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
}
