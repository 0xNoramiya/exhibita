// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";
import "../Launch.Participate.t.sol";

contract Exploit_31_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_specific_timing", 1);

        _setupLaunchGroup();

        address attacker = address(0xA11CE);
        _attacker(attacker);
        _protocol(address(launch));

        // Fund attacker with currency (admin holds the minted supply)
        vm.prank(admin.addr);
        currency.transfer(attacker, 2000 * 10 ** launch.tokenDecimals());

        uint256 balBefore = currency.balanceOf(attacker);

        // Attacker participates at the admin-set static tokenPriceBps
        ParticipationRequest memory req = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: testLaunchGroupId,
            launchParticipationId: bytes32(uint256(0x1234)),
            userId: bytes32(uint256(0x5678)),
            userAddress: attacker,
            tokenAmount: 1000 * 10 ** launch.tokenDecimals(),
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(req));

        vm.startPrank(attacker);
        currency.approve(address(launch), type(uint256).max);
        launch.participate(req, sig);
        vm.stopPrank();

        uint256 balAfter = currency.balanceOf(attacker);

        // Claimed harm: attacker profits from stale price by buying undervalued tokens
        // and immediately selling them at the new market price. On-chain there is no
        // DEX/market oracle and participate() transfers no tokens to the user, so the
        // attacker can only spend currency and never realizes a profit.
        assertGt(balAfter, balBefore, "attacker did not profit from stale price");
    }
}
