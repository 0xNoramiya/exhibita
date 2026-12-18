// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9012_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Step 1: owner sets fee wallet to zero -- claimed to succeed with no guard
        blueprint.setFeeCollectionWalletAddress(address(0));
        assertEq(address(blueprint.feeCollectionWalletAddress()), address(0), "fee wallet not zero");

        // Step 2: set up a paid agent creation flow
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        mockToken.mint(address(this), 1000e18);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Step 3: this call would route fees to address(0)
        blueprint.createAgentWithToken(
            projectId, "proposal", dummyAddress, "https://server.crestal.network", address(mockToken)
        );
    }
}
