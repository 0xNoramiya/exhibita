// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L00_r4 is ExhibitHarness {
    address constant USER = address(0xBEEF);
    address constant WORKER = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        // Normal setup: enable mockToken as a payment address.
        blueprint.addPaymentAddress(address(mockToken));

        // Path A: request created via createAgentWithToken -> deploymentOwners[requestID] is set.
        bytes32 projectA = keccak256("projectA");
        vm.prank(USER);
        bytes32 reqA = blueprint.createAgentWithToken(
            projectA, "propA", address(0), "https://example.com", address(mockToken)
        );
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(projectA, reqA);
        bool okA = _tryUpdate(projectA, reqA, "cfgA");

        // Path B: request created via createProjectIDAndDeploymentRequest -> deploymentOwners unset.
        bytes32 projectB = keccak256("projectB");
        vm.prank(USER);
        bytes32 reqB = blueprint.createProjectIDAndDeploymentRequest(projectB, "propB", "https://example.com");
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(projectB, reqB);
        bool okB = _tryUpdate(projectB, reqB, "cfgB");

        // The same legitimate user, same flow, must get the same outcome.
        // The bug: path A succeeds while path B reverts ("Only deployment owner can update config").
        assertTrue(okA, "createAgent path should succeed");
        assertFalse(okB, "createProjectIDAndDeploymentRequest path should fail");
    }

    function _tryUpdate(bytes32 projectId, bytes32 requestID, string memory cfg) private returns (bool) {
        vm.prank(USER);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSelector(
                blueprint.updateWorkerDeploymentConfig.selector,
                address(mockToken), projectId, requestID, cfg
            )
        );
        return ok;
    }
}
