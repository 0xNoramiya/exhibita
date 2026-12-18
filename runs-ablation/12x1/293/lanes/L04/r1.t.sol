// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_293_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xB0B);
        address attacker = address(0xBAD);
        address worker = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);
        _victim(victim);
        _attacker(attacker);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 0);

        bytes32 pid = keccak256("proj-l04");
        string memory prop = "base64Proposal";
        string memory url = "serverURL";

        vm.prank(victim);
        bytes32 reqId = blueprint.createProjectIDAndDeploymentRequest(pid, prop, url);

        vm.prank(worker);
        blueprint.submitDeploymentRequest(pid, reqId);

        // Attacker tries to update: must revert (not owner, deploymentOwners is zero)
        vm.prank(attacker);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, reqId, "newConfig");

        // Victim (original creator) tries to update: also reverts because deploymentOwners was never set
        vm.prank(victim);
        vm.expectRevert("Only deployment owner can update config");
        blueprint.updateWorkerDeploymentConfig(address(mockToken), pid, reqId, "newConfig");
    }
}
