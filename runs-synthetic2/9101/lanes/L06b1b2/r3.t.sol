// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9101_L06b1b2_r3 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1); // relies on off-chain token price movement

        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // 1. Owner configures payment token and flat fee of 100 tokens.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // 2. Attacker acquires tokens and approves the protocol.
        mockToken.mint(ATTACKER, 100e18);
        vm.prank(ATTACKER);
        mockToken.approve(address(blueprint), 100e18);

        // 3. Attacker creates an agent paying the configured cost.
        vm.prank(ATTACKER);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        );

        // 4. Claimed harm: protocol received less than the intended 100e18 fee.
        //    This assertion FAILS because the contract charges exactly the configured cost,
        //    so no on-chain underpayment vulnerability exists.
        uint256 received = mockToken.balanceOf(blueprint.feeCollectionWalletAddress());
        assertLt(received, 100e18, "no underpayment: full configured fee was charged");
    }
}
