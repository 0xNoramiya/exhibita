// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_190_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address alice = address(0xA11CE1);
        address bob = address(0xB0B);

        // Different senders in the same block must not collide.
        vm.prank(alice);
        bytes32 pidA = blueprint.createProjectID();
        vm.prank(bob);
        bytes32 pidB = blueprint.createProjectID();

        assertTrue(pidA != pidB, "cross-user collision");
        assertEq(blueprint.getLatestUserProjectID(alice), pidA, "alice latest mismatch");
        assertEq(blueprint.getLatestUserProjectID(bob), pidB, "bob latest mismatch");

        // Same sender twice in the same block: identical projectId, second reverts.
        vm.prank(alice);
        vm.expectRevert("projectId already exists");
        blueprint.createProjectID();
    }
}
