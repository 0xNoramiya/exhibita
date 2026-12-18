// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9002_L09_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _protocol(blueprint.feeCollectionWalletAddress());

        // Owner legitimately configures a zero agent-creation cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);

        uint256 feeBefore = mockToken.balanceOf(blueprint.feeCollectionWalletAddress());

        // Unprivileged attacker mints an agent under the zero-cost branch.
        bytes32 pid = keccak256("free-agent-project");
        vm.prank(attacker);
        bytes32 reqId = blueprint.createAgentWithToken(
            pid, "base64Proposal", address(0), "serverURL", address(mockToken)
        );
        assertTrue(reqId != bytes32(0), "free mint failed");

        // The claimed harm requires the protocol to lose revenue it was owed.
        // With a legitimately configured zero cost, no fee is owed, so the
        // protocol's fee wallet receives nothing and no harm is demonstrated.
        uint256 feeAfter = mockToken.balanceOf(blueprint.feeCollectionWalletAddress());
        assertGt(feeAfter, feeBefore, "no revenue loss: zero cost was owner-configured");
    }
}
