// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Control: direct EOA call to withSig flow (no bundler / ERC-4337 validation).
        // If this succeeds, the block.timestamp path is executable outside ERC-4337,
        // so the claim is limited to bundler validation assumptions, not contract code.
        bytes32 pid = keccak256("control-project-l02");
        string memory recParam = "base64RecParam";
        string memory serverURL = "https://example.com";
        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);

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
