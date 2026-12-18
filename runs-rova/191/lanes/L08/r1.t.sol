// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "forge-std/Test.sol";

contract Exploit_191_L08_r1 is ExhibitHarness {
    bytes32 constant GROUP = keccak256("boundary-group");
    bytes32 constant USER = keccak256("boundary-user");
    bytes32 constant PART1 = keccak256("boundary-part-1");
    bytes32 constant PART2 = keccak256("boundary-part-2");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(user1);
        _protocol(address(launch));

        _setupGroup();
        _initialParticipation();
        _expectBoundaryUpdateReverts();
    }

    function _setupGroup() private {
        CurrencyConfig memory cfg = CurrencyConfig({
            tokenPriceBps: 2 * 10 ** currency.decimals(),
            isEnabled: true
        });

        LaunchGroupSettings memory settings = LaunchGroupSettings({
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            minTokenAmountPerUser: 0,
            maxTokenAmountPerUser: 50 * 10 ** launch.tokenDecimals(),
            maxTokenAllocation: 10000 * 10 ** launch.tokenDecimals(),
            finalizesAtParticipation: false,
            status: LaunchGroupStatus.ACTIVE
        });

        vm.startPrank(manager);
        launch.createLaunchGroup(GROUP, address(currency), cfg, settings);
        vm.stopPrank();
    }

    function _initialParticipation() private {
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP,
            launchParticipationId: PART1,
            userId: USER,
            userAddress: user1,
            tokenAmount: 49 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory sig = _signRequest(abi.encode(req));

        vm.startPrank(user1);
        currency.approve(address(launch), type(uint256).max);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _expectBoundaryUpdateReverts() private {
        uint256 targetTokens = 50 * 10 ** launch.tokenDecimals();

        UpdateParticipationRequest memory req = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP,
            prevLaunchParticipationId: PART1,
            newLaunchParticipationId: PART2,
            userId: USER,
            userAddress: user1,
            tokenAmount: targetTokens,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory sig = _signRequest(abi.encode(req));

        vm.startPrank(user1);
        vm.expectRevert(
            abi.encodeWithSelector(
                Launch.MaxUserTokenAllocationReached.selector,
                GROUP,
                USER,
                49 * 10 ** launch.tokenDecimals(),
                targetTokens
            )
        );
        launch.updateParticipation(req, sig);
        vm.stopPrank();

        assertEq(
            launch.getUserTokensByLaunchGroup(GROUP, USER),
            49 * 10 ** launch.tokenDecimals(),
            "user tokens should remain unchanged after false revert"
        );
    }
}
