// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_293_L04_r1 is ExhibitHarness {
    address internal constant USER_A = address(0xA11CE);
    address internal constant USER_B = address(0xB0B);
    address internal constant WORKER = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _setupPayment();

        bytes32 normalProject = bytes32(uint256(1));
        bytes32 normalRequest = _createNormalRequest(normalProject);
        _pickup(normalProject, normalRequest);
        bool okBefore = _probeUpdate(normalProject, normalRequest);
        assertTrue(okBefore, "normal update failed");

        bytes32 directProject = bytes32(uint256(2));
        bytes32 directRequest = _createDirectRequest(directProject);
        _pickup(directProject, directRequest);
        bool okAfter = _probeUpdate(directProject, directRequest);
        assertFalse(okAfter, "direct request update still works");

        // L04: User B cannot create another request on User A's existing project.
        vm.prank(USER_B);
        (bool success,) = address(blueprint).call(
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                directProject,
                "proposalB",
                "serverB"
            )
        );
        assertFalse(success, "userB created on existing project");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function _createNormalRequest(bytes32 project) private returns (bytes32) {
        vm.prank(USER_A);
        return blueprint.createAgentWithToken(
            project,
            "proposal",
            address(0),
            "server",
            address(mockToken)
        );
    }

    function _createDirectRequest(bytes32 project) private returns (bytes32) {
        vm.prank(USER_A);
        return blueprint.createProjectIDAndDeploymentRequest(project, "proposal", "server");
    }

    function _pickup(bytes32 project, bytes32 request) private {
        vm.prank(WORKER);
        blueprint.submitDeploymentRequest(project, request);
    }

    function _probeUpdate(bytes32 project, bytes32 request) private returns (bool) {
        bytes memory data = abi.encodeWithSignature(
            "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
            address(mockToken),
            project,
            request,
            "updated"
        );
        vm.startPrank(USER_A);
        bool ok = _probe("updateWorkerDeploymentConfig", address(blueprint), data);
        vm.stopPrank();
        return ok;
    }
}
