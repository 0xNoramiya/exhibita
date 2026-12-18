// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_191_L10_r1 is ExhibitHarness {
    bytes32 private constant GROUP = keccak256("control-group-1to1");
    bytes32 private constant PART1 = keccak256("control-part-1");
    bytes32 private constant PART2 = keccak256("control-part-2");
    bytes32 private constant USER = keccak256("control-user");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _createGroup();
        _participate();
        _updateToMin();
    }

    function _createGroup() private {
        uint256 unit = 10 ** launch.tokenDecimals();
        CurrencyConfig memory cfg = CurrencyConfig({
            tokenPriceBps: 1 * 10 ** currency.decimals(),
            isEnabled: true
        });
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * unit,
            minTokenAmountPerUser: 40 * unit,
            maxTokenAmountPerUser: 3000 * unit,
            status: LaunchGroupStatus.ACTIVE
        });
        vm.prank(manager);
        launch.createLaunchGroup(GROUP, address(currency), cfg, settings);
    }

    function _participate() private {
        uint256 unit = 10 ** launch.tokenDecimals();
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP,
            launchParticipationId: PART1,
            userId: USER,
            userAddress: user1,
            tokenAmount: 50 * unit,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.startPrank(user1);
        currency.approve(address(launch), 50 * unit);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _updateToMin() private {
        uint256 unit = 10 ** launch.tokenDecimals();
        uint256 beforeBal = currency.balanceOf(user1);
        UpdateParticipationRequest memory req = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP,
            prevLaunchParticipationId: PART1,
            newLaunchParticipationId: PART2,
            userId: USER,
            userAddress: user1,
            tokenAmount: 40 * unit,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.prank(user1);
        launch.updateParticipation(req, sig);

        // Control: at 1:1 the mixed-unit check evaluates 50 - 10 = 40 and passes.
        assertEq(launch.getUserTokensByLaunchGroup(GROUP, USER), 40 * unit, "user tokens should be 40");
        assertEq(currency.balanceOf(user1) - beforeBal, 10 * unit, "refund should be 10");
    }
}
