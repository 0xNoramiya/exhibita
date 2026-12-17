// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_293_L06_r1 is ExhibitHarness {
    address internal constant CREATOR = address(0xC0FFEE);
    address internal constant WORKER = address(0xBEEF);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        _setupPayment();

        bytes32 pid = keccak256("L06-project");
        string memory proposal = "base64Proposal";
        string memory url = "https://example.com";

        vm.prank(CREATOR);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);

        // Worker picks up the public deployment request.
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(pid, requestID);

        // Worker submits proof of deployment.
        vm.prank(WORKER);
        blueprint.submitProofOfDeployment(pid, requestID, "proof");

        // Creator should be able to update config, but deploymentOwners[requestID] is unset.
        vm.prank(CREATOR);
        vm.expectRevert(bytes("Only deployment owner can update config"));
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, requestID, "updatedConfig");
    }
}
