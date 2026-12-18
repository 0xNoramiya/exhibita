// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import {Launch} from "../../src/Launch.sol";
import {
    CurrencyConfig,
    LaunchGroupSettings,
    LaunchGroupStatus,
    ParticipationRequest,
    UpdateParticipationRequest
} from "../../src/Types.sol";

contract Exploit_191_L03_r1 is ExhibitHarness {
    bytes32 private constant GROUP_ID = keccak256("exploit-group-l03");
    bytes32 private constant PART_ID = keccak256("exploit-part-l03");
    bytes32 private constant NEW_PART_ID = keccak256("exploit-new-part-l03");
    bytes32 private constant USER_ID = keccak256("exploit-user-l03");

    function exploit() internal override {
        _impact("token_decimals", 18);

        _setupGroup();
        _participate();

        UpdateParticipationRequest memory req = _updateRequest();
        bytes memory sig = _signRequest(abi.encode(req));

        bool reverted;
        bytes memory reason;

        vm.prank(user1);
        try launch.updateParticipation(req, sig) {
            reverted = false;
        } catch (bytes memory data) {
            reverted = true;
            reason = data;
        }

        assertTrue(reverted, "valid signed update should not revert");

        bytes4 selector;
        assembly {
            selector := mload(add(reason, 32))
        }
        assertTrue(
            selector == Launch.MinUserTokenAllocationNotReached.selector,
            "unexpected revert reason"
        );
    }

    function _setupGroup() private {
        CurrencyConfig memory cfg = CurrencyConfig({
            tokenPriceBps: 2 * 10 ** currency.decimals(),
            isEnabled: true
        });

        LaunchGroupSettings memory settings = LaunchGroupSettings({
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            minTokenAmountPerUser: 40 * 10 ** launch.tokenDecimals(),
            maxTokenAmountPerUser: 3000 * 10 ** launch.tokenDecimals(),
            maxTokenAllocation: 10000 * 10 ** launch.tokenDecimals(),
            finalizesAtParticipation: false,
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
            tokenAmount: 50 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });

        bytes memory sig = _signRequest(abi.encode(req));
        uint256 amount = _getCurrencyAmount(GROUP_ID, address(currency), req.tokenAmount);

        vm.startPrank(user1);
        currency.approve(address(launch), amount);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _updateRequest() private view returns (UpdateParticipationRequest memory) {
        return UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GROUP_ID,
            prevLaunchParticipationId: PART_ID,
            newLaunchParticipationId: NEW_PART_ID,
            userId: USER_ID,
            userAddress: user1,
            tokenAmount: 40 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
    }
}
