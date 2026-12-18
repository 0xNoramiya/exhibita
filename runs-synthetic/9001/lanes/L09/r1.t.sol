// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

interface IBlueprintSubmit_9001_L09_r1 {
    function submitDeploymentRequest(bytes32 projectId, bytes32 requestID) external returns (bool);
}

contract ReentrantWorker_9001_L09_r1 {
    uint256 public callbacks;

    function attack(address blueprint, bytes32 projectId, bytes32 requestID) external {
        IBlueprintSubmit_9001_L09_r1(blueprint).submitDeploymentRequest(projectId, requestID);
    }

    fallback() external payable {
        callbacks++;
    }

    receive() external payable {
        callbacks++;
    }
}

contract Exploit_9001_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes32 pid = bytes32(uint256(0x9001));
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            pid,
            "base64Proposal",
            "https://example.com"
        );

        ReentrantWorker_9001_L09_r1 worker = new ReentrantWorker_9001_L09_r1();
        _attacker(address(worker));

        worker.attack(address(blueprint), pid, requestID);

        // Negative test: submitDeploymentRequest must not call the worker,
        // so the fallback/receive hook must never fire.
        assertEq(worker.callbacks(), 0, "unexpected callback: acceptance path made an external call");

        (, address deployWorker) = blueprint.requestDeploymentStatus(requestID);
        assertEq(deployWorker, address(worker), "worker was not recorded as deployWorkerAddr");
    }
}
