// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_256_L02_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xBADBEEF);
    address constant VICTIM = address(0xB0B);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);
        _victim(VICTIM);
        _protocol(address(blueprint));

        // Normal admin setup: enable payment token and set costs
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker acquires dust tokens and approves the protocol
        mockToken.mint(ATTACKER, 1);
        vm.prank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Attacker calls the only unguarded writer of userTopUpMp with dust
        vm.prank(ATTACKER);
        blueprint.userTopUp(address(mockToken), 1);

        // Mapping entry was mutated
        uint256 recorded = blueprint.userTopUpMp(ATTACKER, address(mockToken));
        assertEq(recorded, 1, "topup not recorded");

        // Claimed harmful outcome: attacker mutated protocol state for free.
        // This fails because userTopUp actually pulls the tokens from the attacker.
        assertEq(mockToken.balanceOf(ATTACKER), 1, "attacker paid, no free mutation");
    }
}
