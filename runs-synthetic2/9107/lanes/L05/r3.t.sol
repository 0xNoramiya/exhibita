// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9107_L05_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_front_run", 1);

        address attackerA = address(0xA11CE1);
        address attackerB = address(0xA11CE2);
        _attacker(attackerA);
        _attacker(attackerB);

        // Admin setup: enable payment token and set create-agent cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Fund attacker A and approve protocol
        mockToken.mint(attackerA, 1000e18);
        vm.prank(attackerA);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Step 1: Attacker A seeds userTopUpMp[attackerA][token] = 1
        vm.prank(attackerA);
        blueprint.userTopUp(address(mockToken), 1);

        // Step 2: Attacker B would need a setter for a hypothetical new variable
        // inserted before userTopUpMp in a future implementation. No such setter
        // or upgrade path exists in the in-scope code, so the slot cannot be inflated.
        // Assert the claimed inflated balance; this fails because the vulnerability
        // cannot be demonstrated against the current code.
        uint256 bal = blueprint.userTopUpMp(attackerA, address(mockToken));
        assertGt(bal, 1, "inflated balance not achieved");
    }
}
