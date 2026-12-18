// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_31_L00_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_specific_timing", 1);

        _setupLaunchGroup();

        address attacker = address(0xA11CE);
        _attacker(attacker);
        _protocol(address(launch));
        _measureToken(address(currency));

        uint256 amount = 1000 * 10 ** launch.tokenDecimals();
        // Fund the attacker from a normal user's balance (real token transfer).
        vm.prank(user1);
        currency.transfer(attacker, 2000 * 10 ** launch.tokenDecimals());

        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: bytes32(uint256(0x1234)),
            userId: bytes32(uint256(0x5678)),
            userAddress: attacker,
            tokenAmount: amount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));

        uint256 balBefore = currency.balanceOf(attacker);
        vm.startPrank(attacker);
        currency.approve(address(launch), amount);
        launch.participate(req, sig);
        vm.stopPrank();

        // Claimed harm: attacker buys tokens below market value and profits.
        // Launch never transfers launch tokens to participants, and the attacker
        // only pays currency, so the attacker's balance cannot increase.
        assertGt(currency.balanceOf(attacker), balBefore, "attacker did not profit from stale price");
    }
}
