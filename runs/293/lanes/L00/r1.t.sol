// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L00_r1 is ExhibitHarness {
    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function _createLegitRequest(address user) private returns (bytes32 pid, bytes32 req) {
        pid = keccak256("legitProject");
        vm.prank(user);
        req = blueprint.createAgentWithToken(pid, "proposalLegit", workerAddress, "serverLegit", address(mockToken));
    }

    function _createDirectRequest(address user) private returns (bytes32 pid, bytes32 req) {
        pid = keccak256("directProject");
        vm.prank(user);
        req = blueprint.createProjectIDAndDeploymentRequest(pid, "proposalDirect", "serverDirect");
        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, req);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupPayment();

        address user = address(0xB0B);
        bytes4 sel = bytes4(keccak256("updateWorkerDeploymentConfig(address,bytes32,bytes32,string)"));

        (bytes32 pid1, bytes32 req1) = _createLegitRequest(user);
        bytes memory dataBefore = abi.encodeWithSelector(sel, address(mockToken), pid1, req1, "configBefore");
        vm.prank(user);
        bool okBefore = _probe("updateConfig", address(blueprint), dataBefore);
        assertTrue(okBefore, "legit update should succeed");

        (bytes32 pid2, bytes32 req2) = _createDirectRequest(user);
        bytes memory dataAfter = abi.encodeWithSelector(sel, address(mockToken), pid2, req2, "configAfter");
        vm.prank(user);
        bool okAfter = _probe("updateConfig", address(blueprint), dataAfter);
        assertFalse(okAfter, "direct request update should revert");
    }
}
