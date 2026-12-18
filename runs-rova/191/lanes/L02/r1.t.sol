// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_191_L02_r1 is ExhibitHarness {
    bytes32 constant CUSTOM_GROUP = keccak256("customGroup");
    bytes32 constant USER_ID = keccak256("user1");
    bytes32 constant PART_ID = keccak256("part1");
    bytes32 constant NEW_PART_ID = keccak256("part2");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupCustomGroup();
        _participate();
        _expectUpdateRevert();
    }

    function _setupCustomGroup() internal {
        CurrencyConfig memory currencyConfig = CurrencyConfig({
            tokenPriceBps: 100 * 10 ** currency.decimals(),
            isEnabled: true
        });
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * 10 ** launch.tokenDecimals(),
            minTokenAmountPerUser: 10 * 10 ** launch.tokenDecimals(),
            maxTokenAmountPerUser: 3000 * 10 ** launch.tokenDecimals(),
            status: LaunchGroupStatus.ACTIVE
        });
        vm.startPrank(manager);
        launch.createLaunchGroup(CUSTOM_GROUP, address(currency), currencyConfig, settings);
        vm.stopPrank();
    }

    function _participate() internal {
        ParticipationRequest memory request = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: CUSTOM_GROUP,
            launchParticipationId: PART_ID,
            userId: USER_ID,
            userAddress: user1,
            tokenAmount: 1001 * 10 ** 16, // 10.01 tokens
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory signature = _signRequest(abi.encode(request));
        vm.startPrank(user1);
        currency.approve(address(launch), 1001 * 10 ** 18);
        launch.participate(request, signature);
        vm.stopPrank();
    }

    function _expectUpdateRevert() internal {
        UpdateParticipationRequest memory request = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: CUSTOM_GROUP,
            prevLaunchParticipationId: PART_ID,
            newLaunchParticipationId: NEW_PART_ID,
            userId: USER_ID,
            userAddress: user1,
            tokenAmount: 10 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory signature = _signRequest(abi.encode(request));
        vm.expectRevert(abi.encodeWithSelector(
            Launch.MinUserTokenAllocationNotReached.selector,
            CUSTOM_GROUP,
            USER_ID,
            1001 * 10 ** 16,
            10 * 10 ** 18
        ));
        vm.prank(user1);
        launch.updateParticipation(request, signature);
    }
}
