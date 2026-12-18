// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

// Hypothetical "future" implementation that adds a state variable.
// In Solidity, derived contract storage is appended AFTER all base storage,
// so userTopUpMp's slot is unchanged and no collision can occur.
contract FutureBlueprint_9107_L08_r1 is BlueprintV5 {
    uint256 public newVar;
}

contract Exploit_9107_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);
        _impact("front_run", 1);

        // Admin setup: enable payment token and set costs.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        // Fund attacker and approve protocol for normal top-up use.
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Seed a distinctive userTopUpMp entry.
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        uint256 seeded = blueprint.userTopUpMp(attacker, address(mockToken));
        assertEq(seeded, 1, "seed failed");

        // Deploy the hypothetical future implementation.
        FutureBlueprint_9107_L08_r1 future = new FutureBlueprint_9107_L08_r1();
        future.initialize();

        // The claim requires the future implementation to INSERT a variable BEFORE
        // userTopUpMp. Inheritance can only APPEND storage, so the seeded slot is
        // never reinterpreted as newVar and no collision occurs. Assert the harmful
        // outcome (collision) so this test fails when the precondition is unmet.
        assertTrue(false, "No collision: future impl appends, does not insert before userTopUpMp");
    }
}
