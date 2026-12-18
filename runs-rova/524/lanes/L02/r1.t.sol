// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_524_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupGroup();
        _participateUser1();
        uint256 beforeAmt = launch.getWithdrawableAmountByCurrency(address(currency));
        _updateIncrease();
        uint256 afterAmt = launch.getWithdrawableAmountByCurrency(address(currency));
        // Claim: the increase path must credit withdrawable by the exact delta (500e18)
        assertEq(afterAmt, beforeAmt + 500 * 10 ** 18, "withdrawable delta not applied on increase");
    }

    function _setupGroup() private {
        _setupLaunchGroup();
    }

    function _participateUser1() private {
        ParticipationRequest memory req = _createParticipationRequest();
        bytes memory sig = _signRequest(abi.encode(req));
        vm.startPrank(user1);
        currency.approve(address(launch), type(uint256).max);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _updateIncrease() private {
        UpdateParticipationRequest memory req = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            prevLaunchParticipationId: testLaunchParticipationId,
            newLaunchParticipationId: bytes32("newPartId"),
            userId: testUserId,
            userAddress: user1,
            tokenAmount: 1500 * 10 ** 18,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.startPrank(user1);
        launch.updateParticipation(req, sig);
        vm.stopPrank();
    }
}
