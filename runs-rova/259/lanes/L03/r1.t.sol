// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_259_L03_r1 is ExhibitHarness {
    bytes32 constant GID = "grp259";
    bytes32 constant PID_U1 = "pidu1a";
    bytes32 constant PID_U1B = "pidu1b";
    bytes32 constant PID_U2 = "pidu2a";
    bytes32 constant PID_U2B = "pidu2b";
    bytes32 constant UID1 = "uid1";
    bytes32 constant UID2 = "uid2";

    function _setupGroup3x() internal {
        CurrencyConfig memory cc = CurrencyConfig({tokenPriceBps: 3 * 10 ** currency.decimals(), isEnabled: true});
        LaunchGroupSettings memory s = LaunchGroupSettings({
            finalizesAtParticipation: false,
            startsAt: block.timestamp,
            endsAt: block.timestamp + 1 days,
            maxTokenAllocation: 100000 * 10 ** 18,
            minTokenAmountPerUser: 500 * 10 ** 18,
            maxTokenAmountPerUser: 3000 * 10 ** 18,
            status: LaunchGroupStatus.ACTIVE
        });
        vm.startPrank(manager);
        launch.createLaunchGroup(GID, address(currency), cc, s);
        vm.stopPrank();
    }

    function _participate(address u, bytes32 pid, bytes32 uid, uint256 tokenAmount) internal {
        ParticipationRequest memory r = ParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GID,
            launchParticipationId: pid,
            userId: uid,
            userAddress: u,
            tokenAmount: tokenAmount,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(r));
        vm.startPrank(u);
        currency.approve(address(launch), 3 * tokenAmount);
        launch.participate(r, sig);
        vm.stopPrank();
    }

    function _tryUpdate(address u, bytes32 prevPid, bytes32 newPid, bytes32 uid, uint256 newTokens)
        internal
        returns (bool ok)
    {
        UpdateParticipationRequest memory r = UpdateParticipationRequest({
            chainId: block.chainid,
            launchId: testLaunchId,
            launchGroupId: GID,
            prevLaunchParticipationId: prevPid,
            newLaunchParticipationId: newPid,
            userId: uid,
            userAddress: u,
            tokenAmount: newTokens,
            currency: address(currency),
            requestExpiresAt: block.timestamp + 1 hours
        });
        bytes memory sig = _signRequest(abi.encode(r));
        vm.startPrank(u);
        currency.approve(address(launch), type(uint256).max);
        (ok,) = address(launch).call(
            abi.encodeWithSelector(Launch.updateParticipation.selector, r, sig)
        );
        vm.stopPrank();
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupGroup3x();

        // fund user1 with enough currency (price is 3x)
        vm.prank(admin.addr);
        currency.transfer(user1, 30000 * 10 ** 18);

        // legitimate user2 participates and updates successfully (probe before)
        _participate(user2, PID_U2, UID2, 1000 * 10 ** 18);
        vm.prank(user2);
        _probe("updateParticipation", address(launch), "");
        assertTrue(_tryUpdate(user2, PID_U2, PID_U2B, UID2, 1500 * 10 ** 18), "probe-before failed");

        // attacker: user1 participates near the max (2900 tokens, max 3000)
        _attacker(user1);
        _victim(user1);
        _protocol(address(launch));
        _participate(user1, PID_U1, UID1, 2900 * 10 ** 18);

        // fresh legitimate update: 2900 -> 2950 tokens (within max 3000)
        // additionalCurrencyAmount = 3*2950 - 3*2900 = 150 currency units
        // buggy check: 2900 + 150 = 3050 > 3000 -> reverts
        vm.prank(user1);
        _probe("updateParticipation", address(launch), "");
        bool okAfter = _tryUpdate(user1, PID_U1, PID_U1B, UID1, 2950 * 10 ** 18);
        assertFalse(okAfter, "vulnerable: legit update within max should be blocked");

        // sanity: requested amount is within the per-user max
        assertTrue(2950 * 10 ** 18 <= 3000 * 10 ** 18, "sanity");
    }
}
