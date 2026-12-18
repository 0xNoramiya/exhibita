// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L05_r1 is ExhibitHarness {
    address internal constant CREATOR = address(0xC0FFEE);
    address internal constant WORKER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Admin configures payment token and costs.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 10e18);

        // Creator funds and approves the protocol.
        mockToken.mint(CREATOR, 1000e18);
        vm.prank(CREATOR);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Creator creates an agent via token path.
        bytes32 pid = keccak256("control-project");
        vm.prank(CREATOR);
        bytes32 requestID = blueprint.createAgentWithToken(
            pid, "base64Proposal", address(0), "server.url", address(mockToken)
        );

        // Worker picks up the request so status != Issued.
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(pid, requestID);

        // Creator updates the deployment config; must succeed because deploymentOwners was set.
        vm.prank(CREATOR);
        blueprint.updateWorkerDeploymentConfig(
            address(mockToken), pid, requestID, "updatedConfig"
        );

        // Baseline control: the update path succeeded for a createAgentWithToken request.
        assertTrue(true, "control baseline executed");
    }
}
