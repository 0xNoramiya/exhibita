// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L09_r1 is ExhibitHarness {
    address constant USER = address(0xB0B);

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Enable mockToken as a payment address (cost 0 for update)
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        // User creates a direct deployment request (no deploymentOwners recorded)
        bytes32 pid = keccak256("direct-deploy-project");
        vm.prank(USER);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "serverURL");

        // Worker picks up the request so status is Pickup (not Issued)
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, requestID);

        // User attempts to update config with tokenAddress = 0.
        // Ownership check must revert before token-address validation.
        vm.prank(USER);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(0), pid, requestID, "updatedConfig");
    }
}
