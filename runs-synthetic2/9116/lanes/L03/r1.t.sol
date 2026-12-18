// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9116_L03_r1 is ExhibitHarness {
    address internal victim = address(0xBEEF);
    address internal attacker = address(0xCAFE);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setup();

        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 attackerBefore = mockToken.balanceOf(attacker);

        // Victim broadcasts a large top-up.
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 500e18);

        // Attacker attempts the claimed MEV sandwich. There is no AMM pool in-scope
        // and the protocol performs only a direct safeTransferFrom, so no price-impact
        // extraction is possible. Attacker cannot profit from the protocol.
        vm.prank(attacker);
        // (no profitable protocol interaction exists)

        uint256 victimLoss = victimBefore - mockToken.balanceOf(victim);
        uint256 attackerProfit = mockToken.balanceOf(attacker) - attackerBefore;

        // Harmful outcome claimed: victim loses MORE than the credited top-up amount
        // and the attacker extracts value. Neither occurs -> assertion fails.
        assertGt(victimLoss, 500e18, "no sandwich extraction occurred");
        assertGt(attackerProfit, 0, "attacker did not profit");
    }
}
