// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xBEEF);
        bytes32 pid = keccak256("direct-deployment-project");

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        vm.prank(user);
        bytes32 req = blueprint.createProjectIDAndDeploymentRequest(
            pid, "base64Proposal", "https://server.example"
        );

        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, req);

        bytes memory data = abi.encodeWithSignature(
            "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
            address(mockToken),
            pid,
            req,
            "updatedConfig"
        );

        vm.prank(user);
        (bool ok,) = address(blueprint).call(data);
        assertFalse(ok, "creator should be blocked from updating config");
    }
}
