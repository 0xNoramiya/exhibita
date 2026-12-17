// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_205_L05_r2 is ExhibitHarness {
    MockERC721 internal nft;
    address internal attacker = address(0xBEEF);

    function _setupNft() private {
        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, 1);
        nft.mint(attacker, 2);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setupNft();

        bytes32 pid = projectId;
        string memory prop = "base64Proposal";

        vm.startPrank(attacker);
        bytes32 req1 = blueprint.createAgentWithNFT(pid, prop, address(0), "url1", 1);

        // Same block, different serverURL (claimed precondition)
        bool sameBlockOk;
        try blueprint.createAgentWithNFT(pid, prop, address(0), "url2", 2) returns (bytes32) {
            sameBlockOk = true;
        } catch {
            sameBlockOk = false;
        }

        // Different block, different serverURL (hypothesis L05)
        vm.roll(block.number + 1);
        vm.warp(block.timestamp + 1);
        bool diffBlockOk;
        try blueprint.createAgentWithNFT(pid, prop, address(0), "url3", 2) returns (bytes32) {
            diffBlockOk = true;
        } catch {
            diffBlockOk = false;
        }
        vm.stopPrank();

        // The claim requires a second request to be creatable for the same projectId.
        // setProjectId() has the newProject modifier and reverts on any second call,
        // so neither same-block nor cross-block collision is reachable.
        assertTrue(sameBlockOk || diffBlockOk, "precondition unreachable: second request always reverts");
    }
}
