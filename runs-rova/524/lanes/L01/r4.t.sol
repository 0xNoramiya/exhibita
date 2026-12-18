// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_524_L01_r4 is ExhibitHarness {
    function _createFinalizeGroup() private returns (bytes32 gid) {
        gid = keccak256("finalizeGroupL01");
        CurrencyConfig memory cc = CurrencyConfig({tokenPriceBps: 1e18, isEnabled: true});
        LaunchGroupSettings memory s = LaunchGroupSettings({
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            minTokenAmountPerUser: 500e18,
            maxTokenAmountPerUser: 3000e18,
            maxTokenAllocation: 10000e18,
            finalizesAtParticipation: true,
            status: LaunchGroupStatus.ACTIVE
        });
        vm.startPrank(manager);
        launch.createLaunchGroup(gid, address(currency), cc, s);
        vm.stopPrank();
    }

    function _participate(bytes32 gid, bytes32 pid, bytes32 uid, address user, uint256 amount) private {
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: gid,
            launchParticipationId: pid,
            userId: uid,
            userAddress: user,
            tokenAmount: amount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.startPrank(user);
        currency.approve(address(launch), amount);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes32 gid = _createFinalizeGroup();

        // First participation creates the currency key in _withdrawableAmountByCurrency.
        _participate(gid, keccak256("p1"), keccak256("u1"), user1, 1000e18);
        // Second participation updates the EXISTING key (EnumerableMap.set returns false but updates).
        _participate(gid, keccak256("p2"), keccak256("u2"), user2, 1000e18);

        uint256 w = launch.getWithdrawableAmountByCurrency(address(currency));

        // Claimed harm: the second set silently failed, so only the first 1000e18 is recorded.
        // Reality: set updates existing keys correctly, so w == 2000e18 and this assertion fails,
        // disproving the claim.
        assertEq(w, 1000e18, "claim false: existing-key set updated correctly");
    }
}
