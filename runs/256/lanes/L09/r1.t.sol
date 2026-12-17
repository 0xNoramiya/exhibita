// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../src/Blueprint.sol";

contract Exploit_256_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC4);
        vm.prank(attacker);
        bool ok = _bypass(
            "nonOwnerAddWhitelistAddress",
            address(blueprint),
            abi.encodeCall(Blueprint.addWhitelistAddress, (attacker))
        );

        // If the onlyOwner guard works, this is false and the test fails,
        // confirming the public mapping is not writable by arbitrary callers.
        assertTrue(ok, "non-owner addWhitelistAddress bypass failed");
        assertTrue(blueprint.isWhitelistUser(attacker), "attacker not whitelisted");
    }
}
