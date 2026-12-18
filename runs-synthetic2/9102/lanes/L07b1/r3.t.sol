// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9102_L07b1_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Admin configures the payment token and the agent-creation fee.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker obtains "flash loan" liquidity and approves Blueprint.
        mockToken.mint(attacker, 200e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 balBefore = mockToken.balanceOf(attacker);

        // Step 1: inflate userTopUpMp credited balance.
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Step 2: create agent. Claim says the inflated userTopUpMp should cover
        // the 100e18 fee so no further transfer occurs.
        vm.prank(attacker);
        blueprint.createAgentWithToken(projectId, "proposal", address(0), "url", address(mockToken));

        uint256 balAfter = mockToken.balanceOf(attacker);

        // If the claim were true, attacker would only have spent the 100e18 top-up.
        // In reality payWithERC20 pulls the fee again, so the delta is 200e18.
        assertEq(balBefore - balAfter, 100e18, "fee was charged despite userTopUpMp credit");
    }
}

