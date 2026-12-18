// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address creator = address(0xBEEF);
        _victim(creator);
        _protocol(address(blueprint));

        // Normal admin setup: enable mockToken as a payment token (cost defaults to 0)
        blueprint.addPaymentAddress(address(mockToken));

        bytes32 pid = keccak256("private-deployment-project");
        string memory proposal = "base64ProposalData";
        string memory serverURL = "https://app.crestal.network";
        address privateWorker = address(0xCAFE);

        vm.prank(creator);
        bytes32 requestID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, proposal, privateWorker, serverURL
        );

        // Creator attempts to update the deployment config. Because the private
        // deployment-request path never populates deploymentOwners[requestID],
        // the ownership check must revert.
        vm.prank(creator);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, requestID, "updatedConfig");
    }
}
