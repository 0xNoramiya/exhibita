// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: normal user signs a deployment digest for a fresh project
        address user = vm.addr(0xA11CE);
        bytes32 pid = keccak256("testProject");
        string memory proposal = "base64Proposal";
        string memory url = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Submit via withSig - on-chain this succeeds (no bundler involved)
        vm.prank(user);
        bytes32 requestID =
            blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, url, sig);

        // Claimed DoS: the withSig call should have reverted due to block.timestamp
        // being forbidden in bundler validation. Since it succeeded on-chain,
        // this assertion fails, demonstrating the claim is not an on-chain vulnerability.
        assertTrue(requestID == bytes32(0), "DoS did not occur - withSig succeeded on-chain");
    }
}
