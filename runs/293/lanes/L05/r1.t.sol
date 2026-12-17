// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_293_L05_r1 is ExhibitHarness {
    function _setupPayments() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        address creator = address(0xC0FFEE);
        address worker = address(0xBEEF);
        bytes32 pid = keccak256("direct-deployment-project");
        string memory proposal = "base64Proposal";
        string memory serverURL = "server.url";

        _setupPayments();

        vm.prank(creator);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, serverURL);

        vm.prank(worker);
        bool accepted = blueprint.submitDeploymentRequest(pid, requestID);
        assertTrue(accepted, "worker could not submit deployment request");

        vm.prank(creator);
        bool reverted;
        try blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, requestID, "updatedConfig") {
            reverted = false;
        } catch {
            reverted = true;
        }

        assertTrue(reverted, "update succeeded; deploymentOwners was populated");
    }
}
