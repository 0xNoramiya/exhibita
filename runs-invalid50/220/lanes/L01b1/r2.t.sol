// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L01b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        // The claim is a Biconomy/ERC-4337 bundler validation issue, not a contract bug.
        // This control shows the block.timestamp path is executable directly from an EOA.
        _impact("cond_bundler_validation", 1);

        address victim = vm.addr(0xA11CE);
        address attacker = vm.addr(0xB0B);
        address third = vm.addr(0xCAFE);
        _victim(victim);
        _attacker(attacker);

        // Control: direct EOA withSig calls succeed for multiple distinct accounts.
        _runWithSig(0xA11CE, keccak256("project-victim"));
        _runWithSig(0xB0B, keccak256("project-attacker"));
        _runWithSig(0xCAFE, keccak256("project-third"));

        // Repeat to show the flow is repeatable (no contract-level DoS).
        _runWithSig(0xA11CE, keccak256("project-victim-2"));
        _runWithSig(0xB0B, keccak256("project-attacker-2"));
        _runWithSig(0xCAFE, keccak256("project-third-2"));
    }

    function _runWithSig(uint256 pk, bytes32 pid) private {
        address signer = vm.addr(pk);
        string memory recParam = "base64RecParam";
        string memory serverURL = "https://example.com";
        bytes32 digest = blueprint.getRequestProposalDigest(pid, recParam, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(signer);
        bytes32 requestID = blueprint.createProjectIDAndProposalRequestWithSig(pid, recParam, serverURL, sig);
        assertTrue(requestID != bytes32(0), "withSig direct call failed");
        assertEq(blueprint.getLatestProposalRequestID(signer), requestID, "requestID not recorded");
        assertEq(blueprint.getLatestUserProjectID(signer), pid, "projectID not recorded");
    }
}
