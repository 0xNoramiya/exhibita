// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import "./ExhibitHarness.sol";
import "../Launch.Participate.t.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_252_L08_r1 is ExhibitHarness {
    bytes32 constant USER2_PARTICIPATION_ID = keccak256("user2-part");
    bytes32 constant USER2_ID = keccak256("user2-id");
    bytes32 constant NEW_PARTICIPATION_ID = keccak256("new-part");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(user1);
        _protocol(address(launch));
        _measureToken(address(currency));

        _setupGroupWithPrice2();

        // user1 (attacker/victim) participates with 1000 tokens at price 2 => 2000 currency
        _participate(user1, testLaunchParticipationId, testUserId, 1000e18);
        //