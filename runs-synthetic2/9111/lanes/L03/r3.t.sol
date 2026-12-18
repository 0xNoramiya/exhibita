// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9111_L03_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address victim = vm.addr(0xB0B);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        address attacker = vm.addr(0xA11CE);
        _attacker(attacker);

        // Baseline: legitimate userTopUp succeeds
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Attacker attempts to front-run permit. MockERC20 has no permit function,
        // and payWithERC20 does not call permit at all. So no DoS can occur.

        // Fresh operation by another user
        address victim2 = vm.addr(0xB0B2);
        mockToken.mint(victim2, 1000e18);
        vm.prank(victim2);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim2);
        bool okAfter = true;
        try blueprint.userTopUp(address(mockToken), 100e18) {
            okAfter = true;
        } catch {
            okAfter = false;
        }

        // Assert DoS - will FAIL because no DoS exists
        assertFalse(okAfter, "DoS did not occur");
    }
}
