// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L00_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        string memory prop = "base64Proposal";
        string memory url1 = "https://server1.example";
        string memory url2 = "https://server2.example";

        // Step 1: first deployment request for projectId A in this block
        bytes32 pidA = keccak256("dup-project-A");
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(pidA, prop, url1);

        // Step 2 (claim's exact precondition): same projectId, same proposal, different serverURL, same block.
        // This reverts at setProjectId ("projectId already exists"), so the overwrite cannot even be reached.
        bool samePidOk;
        try blueprint.createProjectIDAndDeploymentRequest(pidA, prop, url2) {
            samePidOk = true;
        } catch {}
        assertFalse(samePidOk, "same-projectId second request unexpectedly succeeded");

        // Closest reachable variant: same user, same block, same base64Proposal,
        // but a fresh projectId (the only way a second request can be created at all).
        bytes32 pidB = keccak256("dup-project-B");
        bytes32 req2 = blueprint.createProjectIDAndDeploymentRequest(pidB, prop, url2);

        // Claim asserts the hardcoded index 0 makes the two requestIDs collide / overwrite.
        // requestID = keccak(timestamp, user, proposal, chainid, projectId, index) — projectId differs,
        // so no collision and no overwrite occurs.
        assertEq(req1, req2, "no requestID collision: claim's overwrite does not reproduce");

        // Both requests independently finalizable by a worker (no lost request)
        address w = address(0xBEEF);
        vm.prank(w);
        bool ok1 = blueprint.submitDeploymentRequest(pidA, req1);
        vm.prank(w);
        bool ok2 = blueprint.submitDeploymentRequest(pidB, req2);
        assertTrue(ok1 && ok2, "both requests should be independently finalizable");
    }
}
