// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L00_r2 is ExhibitHarness {
    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        address user = address(0xB0B);
        _victim(user);
        _protocol(address(blueprint));

        _setupPayment();

        // Control: a request created via createAgentWithToken records deploymentOwners
        bytes32 p1 = bytes32(uint256(1));
        vm.startPrank(user);
        bytes32 r1 = blueprint.createAgentWithToken(p1, "proposal", address(0), "url", address(mockToken));
        blueprint.submitDeploymentRequest(p1, r1);
        blueprint.updateWorkerDeploymentConfig(address(mockToken), p1, r1, "updated");
        vm.stopPrank();

        // Bug: a request created via createProjectIDAndDeploymentRequest leaves deploymentOwners unset
        bytes32 p2 = bytes32(uint256(2));
        vm.startPrank(user);
        bytes32 r2 = blueprint.createProjectIDAndDeploymentRequest(p2, "proposal", "url");
        blueprint.submitDeploymentRequest(p2, r2);
        vm.stopPrank();

        // The same user cannot update the config for their own request
        vm.prank(user);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(mockToken), p2, r2, "updated");
    }
}
