// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L08_r1 is ExhibitHarness {
    bytes32 constant PID = keccak256("lock-project");
    address constant USER = address(0xBEEF);
    address constant WORKER = address(0xCAFE);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupPayment();

        // User creates a deployment request via the direct path (no deploymentOwners recorded).
        vm.prank(USER);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            PID, "base64Proposal", "https://server"
        );

        // Worker accepts the request, moving status from Issued to Pickup.
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(PID, requestID);

        // Creator attempts to update config; should revert because deploymentOwners[requestID] == 0.
        bool reverted;
        vm.prank(USER);
        try blueprint.updateWorkerDeploymentConfig(
            address(mockToken), PID, requestID, "updatedConfig"
        ) {
            reverted = false;
        } catch {
            reverted = true;
        }
        assertTrue(reverted, "update should fail: deploymentOwners never set");
    }
}
