// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        address user = address(0xB0B);
        address worker = address(0xCAFE);
        bytes4 sel = bytes4(keccak256("updateWorkerDeploymentConfig(address,bytes32,bytes32,string)"));

        // Before: legitimate request created via createAgentWithToken (sets deploymentOwners)
        bytes32 pid1 = keccak256("pid1");
        vm.prank(user);
        bytes32 req1 = blueprint.createAgentWithToken(pid1, "prop", worker, "url", address(mockToken));

        bytes memory data1 = abi.encodeWithSelector(sel, address(mockToken), pid1, req1, "newconfig");
        vm.prank(user);
        bool okBefore = _probe("updateConfig", address(blueprint), data1);
        assertTrue(okBefore, "before update should succeed");

        // Attack: private deployment request leaves deploymentOwners[req2] == address(0)
        bytes32 pid2 = keccak256("pid2");
        vm.prank(user);
        bytes32 req2 = blueprint.createProjectIDAndPrivateDeploymentRequest(pid2, "prop", worker, "url");

        // After: creator cannot update because ownership was never recorded
        bytes memory data2 = abi.encodeWithSelector(sel, address(mockToken), pid2, req2, "newconfig");
        vm.prank(user);
        bool okAfter = _probe("updateConfig", address(blueprint), data2);
        assertFalse(okAfter, "after update should revert (vulnerability)");
    }
}
