// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_278_L00_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Set up an ACTIVE launch group with normal settings.
        _setupLaunchGroup();

        // Build a valid signed participation request from user1.
        ParticipationRequest memory req = _createParticipationRequest();
        bytes memory sig = _signRequest(abi.encode(req));

        vm.startPrank(user1);
        currency.approve(
            address(launch),
            _getCurrencyAmount(req.launchGroupId, req.currency, req.tokenAmount)
        );
        (bool ok,) = address(launch).call(
            abi.encodeWithSelector(Launch.participate.selector, req, sig)
        );
        vm.stopPrank();

        // Claim: deposit must revert because the contract lacks a CoinStore<AptosCoin>.
        // On the in-scope EVM code there is no CoinStore concept and the deposit succeeds,
        // so this assertion fails, correctly showing the claim is not demonstrated.
        assertFalse(ok, "claim: participate should revert due to missing CoinStore");
    }
}
