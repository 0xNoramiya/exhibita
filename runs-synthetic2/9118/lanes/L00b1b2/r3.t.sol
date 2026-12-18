// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9118_L00b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xA77AC);
        _attacker(attacker);
        _victim(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        // Owner configures payment token and CREATE_AGENT_OP cost = 150
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 150);

        // Fund attacker and approve protocol
        mockToken.mint(attacker, 1_000_000);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        uint256 N = 10;
        uint256 cost = 150;
        address feeWallet = blueprint.feeCollectionWalletAddress();
        uint256 feeBefore = mockToken.balanceOf(feeWallet);

        for (uint256 i = 0; i < N; i++) {
            bytes32 pid = keccak256(abi.encodePacked("proj-", i));
            vm.prank(attacker);
            blueprint.createAgentWithToken(
                pid, "base64Proposal", address(0), "https://server", address(mockToken)
            );
        }

        uint256 totalPaid = mockToken.balanceOf(feeWallet) - feeBefore;

        // Claimed bug: truncation should cause underpayment (totalPaid < N*cost).
        // Real code charges full cost each call, so this assertion fails.
        assertLt(totalPaid, N * cost, "no underpayment: full cost charged");
    }
}
