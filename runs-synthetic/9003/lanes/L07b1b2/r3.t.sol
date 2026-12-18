// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9003_L07b1b2_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        address victim = address(0xCAFE);
        _attacker(attacker);
        _victim(victim);
        _protocol(address(blueprint));

        // Set up NFT contract and mint tokenId to attacker so whitelisted path works.
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, 1);

        // Whitelist the attacker so the whitelisted path is usable.
        blueprint.addWhitelistAddress(attacker);

        // Victim creates a legitimate deployment request (counter becomes 1).
        bytes32 victimProject = keccak256("victimProject");
        vm.prank(victim);
        bytes32 victimReq = blueprint.createProjectIDAndDeploymentRequest(
            victimProject, "victimProposal", "victimURL"
        );

        // Attacker uses a fresh projectId (the whitelisted path calls setProjectId,
        // which reverts on an existing projectId). The claimed counter-wrap collision
        // cannot be reached through real calls since totalDeploymentRequest is only 1.
        bytes32 attackerProject = keccak256("attackerProject");
        vm.prank(attacker);
        bytes32 hijackReq = blueprint.createAgentWithWhitelistUsers(
            attackerProject, "victimProposal", address(0), "victimURL", 1
        );

        // Assert the harmful outcome: attacker's requestID collides with victim's.
        // This fails because the counter cannot wrap, demonstrating no collision.
        assertEq(hijackReq, victimReq, "requestID collision did not occur");
    }
}
