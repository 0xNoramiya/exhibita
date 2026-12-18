// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L05_r4 is ExhibitHarness {
    address internal constant CREATOR = address(0xC0FFEE);
    address internal constant WORKER = address(0xBEEF);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 10e18);
        mockToken.mint(CREATOR, 1000e18);
        vm.prank(CREATOR);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    // Control: createAgentWithToken populates deploymentOwners, so update succeeds.
    function _controlAgentPath() private {
        bytes32 pid = keccak256("control-project");
        vm.prank(CREATOR);
        bytes32 requestID = blueprint.createAgentWithToken(
            pid, "base64Proposal", address(0), "server.url", address(mockToken)
        );
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(pid, requestID);
        vm.prank(CREATOR);
        blueprint.updateWorkerDeploymentConfig(
            address(mockToken), pid, requestID, "updatedConfig"
        );
    }

    // Bug: createProjectIDAndDeploymentRequest leaves deploymentOwners unset,
    // so the legitimate creator cannot update the worker deployment config.
    function _bugDeploymentRequestPath() private {
        bytes32 pid = keccak256("bug-project");
        vm.prank(CREATOR);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            pid, "base64Proposal", "server.url"
        );
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(pid, requestID);
        vm.prank(CREATOR);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(
            address(mockToken), pid, requestID, "updatedConfig"
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        _setupPayment();
        _controlAgentPath();
        _bugDeploymentRequestPath();
    }
}
