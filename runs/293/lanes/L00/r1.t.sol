// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Admin configures payment token with zero update cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        address user = address(0xB0B);
        bytes32 pid = keccak256("direct-deploy-project");
        string memory proposal = "base64Proposal";
        string memory url = "https://server.example";

        // User creates deployment request directly via createProjectIDAndDeploymentRequest
        vm.prank(user);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);

        // Worker picks up the request so status becomes Pickup
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, reqId);

        // User attempts to update config; reverts because deploymentOwners[reqId] is unset
        vm.prank(user);
        vm.expectRevert(bytes("Only deployment owner can update config"));
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, reqId, "updatedConfig");
    }
}
