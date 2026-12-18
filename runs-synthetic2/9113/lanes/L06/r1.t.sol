// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9113_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Owner registers mockToken and sets CREATE_AGENT_OP cost to 1e6 raw base units (1 USDC-style)
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 1e6);

        address victim = address(0xBEEF);
        mockToken.mint(victim, 100e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 100e18);

        _victim(victim);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        uint256 balBefore = mockToken.balanceOf(victim);
        vm.prank(victim);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        );
        uint256 balAfter = mockToken.balanceOf(victim);
        uint256 paid = balBefore - balAfter;

        // Claim: 10^12x overcharge (1e18 paid for a 1-token fee). Assert it; fails when raw-unit config is used.
        assertEq(paid, 1e18, "no overcharge: raw-unit cost config neutralizes claim");
    }
}
