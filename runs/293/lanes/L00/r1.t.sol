// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L00_r1 is ExhibitHarness {
    address internal constant CREATOR = address(0xB0B);

    function exploit() internal override {
        _impact("token_decimals", 18);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        // Baseline: request created through createAgentWithToken records deploymentOwners.
        bytes32 pid1 = bytes32(uint256(1));
        vm.prank(CREATOR);
        bytes32 req1 = blueprint.createAgentWithToken(
            pid1, "proposal1", address(0), "server1", address(mockToken)
        );
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid1, req1);

        vm.prank(CREATOR);
        bool okBefore = _probe(
            "updateConfig",
            address(blueprint),
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken),
                pid1,
                req1,
                "updated1"
            )
        );
        assertTrue(okBefore, "baseline update failed");

        // Direct creation path does not record deploymentOwners[requestID].
        bytes32 pid2 = bytes32(uint256(2));
        vm.prank(CREATOR);
        bytes32 req2 = blueprint.createProjectIDAndDeploymentRequest(pid2, "proposal2", "server2");
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid2, req2);

        vm.prank(CREATOR);
        bool okAfter = _probe(
            "updateConfig",
            address(blueprint),
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                address(mockToken),
                pid2,
                req2,
                "updated2"
            )
        );
        assertFalse(okAfter, "operation still works");

        vm.prank(CREATOR);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid2, req2, "updated2");
    }
}
