// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract ReentrantWorker_9001_L05_r2 {
    BlueprintV5 public bp;
    bytes32 public pid;
    bytes32 public rid;
    bool public reenterSuccess;
    bool public reenterAttempted;

    function attack(BlueprintV5 _bp, bytes32 _pid, bytes32 _rid) external {
        bp = _bp;
        pid = _pid;
        rid = _rid;
        bp.submitDeploymentRequest(pid, rid);
        reenterAttempted = true;
        try bp.submitDeploymentRequest(pid, rid) {
            reenterSuccess = true;
        } catch {
            reenterSuccess = false;
        }
    }
}

contract Exploit_9001_L05_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xA77AC);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Victim creates an open deployment request (status == Issued)
        vm.prank(victim);
        bytes32 rid = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "https://server.example"
        );

        // Attacker's contract picks it up and attempts to re-enter
        ReentrantWorker_9001_L05_r2 worker = new ReentrantWorker_9001_L05_r2();
        _attacker(address(worker));
        vm.prank(attacker);
        worker.attack(blueprint, projectId, rid);

        // Claim: reentrant call succeeds and attacker re-wins assignment.
        // Reality: no external call exists in submitDeploymentRequest, so the
        // second call reverts with "already picked" -> this assertion fails.
        assertTrue(worker.reenterSuccess(), "reentrancy did not succeed - no vulnerability");
    }
}

