// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L08_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        // Admin enables mockToken as a payment address; update cost defaults to 0.
        blueprint.addPaymentAddress(address(mockToken));

        // User creates a direct deployment request (not via createAgent).
        bytes32 pid = keccak256("direct-project");
        vm.prank(user);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "url");

        // A worker accepts the request, moving status from Issued to Pickup.
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, reqId);

        // The legitimate creator tries to update the deployment config.
        vm.prank(user);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken), pid, reqId, "updated-config"
            )
        );

        // The call must revert because deploymentOwners[reqId] was never set.
        assertFalse(ok, "updateWorkerDeploymentConfig should revert for legitimate owner");
    }
}
