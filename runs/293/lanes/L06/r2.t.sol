// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L06_r2 is ExhibitHarness {
    address user;
    address worker;

    function _setup() private {
        user = vm.addr(0xB0B);
        worker = address(0x1234);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        // Direct deployment request path: deploymentOwners is never set.
        vm.prank(user);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "proposal", "url"
        );

        // Worker picks up the request so status becomes Pickup (not Issued).
        vm.prank(worker);
        blueprint.submitDeploymentRequest(projectId, requestID);

        // User attempts to update config; should revert because deploymentOwners unset.
        vm.prank(user);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken), projectId, requestID, "newconfig"
            )
        );
        assertFalse(ok, "update succeeded; deploymentOwners was set");
    }
}
