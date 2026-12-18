// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_31_L04_r1 is ExhibitHarness {
    address internal attacker = address(0xBEEF);
    bytes32 internal constant ATT_USER_ID = "attacker-user-id-0001";
    bytes32 internal constant ATT_PART_1 = "attacker-part-0001";
    bytes32 internal constant ATT_PART_2 = "attacker-part-0002";

    function _fundAttacker() private {
        // user1 holds 2000e18 currency from base setUp
        vm.prank(user1);
        currency.transfer(attacker, 2000 * 10 ** launch.tokenDecimals());
    }

    function _approve() private {
        vm.prank(attacker);
        currency.approve(address(launch), type(uint256).max);
    }

    function _participate(bytes32 partId, uint256 amount) private {
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: partId,
            userId: ATT_USER_ID,
            userAddress: attacker,
            tokenAmount: amount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.prank(attacker);
        launch.participate(req, sig);
    }

    function _cancel(bytes32 partId) private {
        CancelParticipationRequest memory req = CancelParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: partId,
            userId: ATT_USER_ID,
            userAddress: attacker,
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));
        vm.prank(attacker);
        launch.cancelParticipation(req, sig);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        _setupLaunchGroup();
        _fundAttacker();
        _approve();

        _attacker(attacker);
        _protocol(address(launch));
        _measureToken(address(currency));

        uint256 amount = 1000 * 10 ** launch.tokenDecimals();
        uint256 startBal = currency.balanceOf(attacker);

        // Participate at the static (stale) bps
        _participate(ATT_PART_1, amount);
        // Cancel -> refunds exactly the original currencyAmount
        _cancel(ATT_PART_1);
        // Re-participate -> re-quotes at the same static bps
        _participate(ATT_PART_2, amount);

        uint256 endBal = currency.balanceOf(attacker);

        // Claim: attacker retains cheap tokens AND recovers currency (profit).
        // In reality refund == payment and re-participation charges the same bps,
        // so endBal == startBal - amount (no profit). This assertion must fail.
        assertGt(endBal, startBal, "no refund/repricing asymmetry profit");
    }
}
