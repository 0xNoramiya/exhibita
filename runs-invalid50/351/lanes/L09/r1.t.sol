// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L09_r1 is ExhibitHarness {
    address constant USER = address(0xBEEF);
    address constant WORKER = address(0xCAFE);
    bytes32 constant PROJECT1 = bytes32(uint256(1));
    bytes32 constant PROJECT2 = bytes32(uint256(2));
    string constant PROPOSAL = "proposal";
    string constant SERVER_URL = "url";
    string constant UPDATED_CONFIG = "newConfig";

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Admin configures payment token and costs
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        // Fund user and approve protocol
        mockToken.mint(USER, 1000e18);
        vm.prank(USER);
        mockToken.approve(address(blueprint), 1000e18);

        // 1. User creates a direct deployment request (deploymentOwners not set)
        vm.prank(USER);
        bytes32 requestID1 = blueprint.createProjectIDAndDeploymentRequest(PROJECT1, PROPOSAL, SERVER_URL);

        // Worker picks up the request so status is no longer Issued
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(PROJECT1, requestID1);

        // 2. Same user creates an agent via createAgentWithToken (sets deploymentOwners for its own requestID)
        vm.prank(USER);
        blueprint.createAgentWithToken(PROJECT2, PROPOSAL, address(0), SERVER_URL, address(mockToken));

        // 3. User tries to update the original direct request -> must revert due to missing ownership
        vm.prank(USER);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(mockToken), PROJECT1, requestID1, UPDATED_CONFIG);
    }
}
