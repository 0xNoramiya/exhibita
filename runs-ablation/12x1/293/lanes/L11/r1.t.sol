// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L11_r1 is ExhibitHarness {
    address internal constant USER = address(0xB0B);
    address internal constant WORKER = address(0x1234);

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: enable mockToken as payment token with zero costs.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        // 1. User creates a direct deployment request.
        vm.prank(USER);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "proposal", "https://server"
        );

        // 2. Worker picks up the request so status becomes Pickup.
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(projectId, reqId);

        // 3. User creates an agent with token on a different project.
        //    This assigns deploymentOwners only to the new requestID.
        bytes32 project2 = bytes32(uint256(1));
        vm.prank(USER);
        blueprint.createAgentWithToken(
            project2, "proposal2", address(0), "https://server2", address(mockToken)
        );

        // 4. Updating the original request must revert because deploymentOwners[reqId] is still zero.
        vm.prank(USER);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(
            address(mockToken), projectId, reqId, "updatedConfig"
        );
    }
}
