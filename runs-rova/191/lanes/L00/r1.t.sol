// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_191_L00_r1 is ExhibitHarness {
    bytes32 constant GROUP_ID = keccak256("exhibit.group");
    bytes32 constant PART_ID = keccak256("exhibit.part1");
    bytes32 constant NEW_PART_ID = keccak256("exhibit.part2");
    bytes32 constant USER_ID = keccak256("exhibit.user1");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupGroup();
        _participate();
        _attacker(user1);

        (bool ok, bytes memory ret) = _attemptUpdate();
        assertFalse(ok, "valid update should revert due to unit mix");
        bytes4 sel;
        assembly {
            sel := mload(add(ret, 32))
        }
        assertEq(sel, Launch.MinUserTokenAllocationNotReached.selector, "unexpected revert reason");
    }

    function _setupGroup() private {
        CurrencyConfig memory cfg = CurrencyConfig({tokenPriceBps: 2 * 10**18, isEnabled: true});
        LaunchGroupSettings memory settings = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 10000 * 10**18,
            minTokenAmountPerUser: 40 * 10**18,
            maxTokenAmountPerUser: 3000 * 10**18,
            status: LaunchGroupStatus.ACTIVE
        });
        vm.prank(manager);
        launch.createLaunchGroup(GROUP_ID, address(currency), cfg, settings);
    }

    function _participate() private {
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP_ID,
            launchParticipationId: PART_ID,
            userId: USER_ID,
            userAddress: user1,
            tokenAmount: 50 * 10**18,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.startPrank(user1);
        currency.approve(address(launch), 100 * 10**18);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _attemptUpdate() private returns (bool ok, bytes memory ret) {
        UpdateParticipationRequest memory req = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP_ID,
            prevLaunchParticipationId: PART_ID,
            newLaunchParticipationId: NEW_PART_ID,
            userId: USER_ID,
            userAddress: user1,
            tokenAmount: 40 * 10**18,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.prank(user1);
        (ok, ret) = address(launch).call(abi.encodeWithSelector(Launch.updateParticipation.selector, req, sig));
    }
}
