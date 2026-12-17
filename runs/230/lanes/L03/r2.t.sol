// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L03_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // The in-scope blueprint was already initialized in setUp via reinitializer(5).
        // The claim's precondition (uninitialized implementation) is not reachable here.
        // Closest realistic variant: verify that re-initialization is blocked and
        // ownership cannot be taken over.
        (bool ok,) = address(blueprint).call(abi.encodeWithSignature("initialize()"));
        assertFalse(ok, "re-initialization should be blocked");

        // Ownership remains with the deployer (address(this)).
        assertEq(blueprint.owner(), address(this));
    }
}
