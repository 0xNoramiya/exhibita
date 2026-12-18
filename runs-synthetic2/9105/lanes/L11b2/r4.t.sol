// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9105_L11b2_r4 is ExhibitHarness {
    MockERC721 nft;
    address attacker = address(0xA11CE);

    function _createAgentWithNFT(bytes32 pid, uint256 tokenId) private returns (bool ok) {
        (ok,) = address(blueprint).call(
            abi.encodeWithSelector(
                bytes4(keccak256("createAgentWithNFT(bytes32,string,address,string,uint256)")),
                pid,
                "prop",
                address(0),
                "url",
                tokenId
            )
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(attacker);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, 1);
        nft.mint(attacker, 257);
        nft.mint(attacker, 513);

        vm.startPrank(attacker);
        bool ok1 = _createAgentWithNFT(bytes32(uint256(1)), 1);
        assertTrue(ok1, "first call failed");
        // Status.Pickup == 2
        assertEq(uint256(blueprint.nftTokenIdMap(1)), 2, "slot 1 not Pickup");

        bool ok2 = _createAgentWithNFT(bytes32(uint256(2)), 257);
        // If a uint8 downcast existed, tokenId 257 would collide with slot 1 and revert.
        assertTrue(ok2, "downcast exists: X+256 reverted");
        vm.stopPrank();

        // resetAgentCreationStatus(attacker, 257) should clear slot 257, not slot 1.
        blueprint.resetAgentCreationStatus(attacker, 257);
        assertEq(uint256(blueprint.nftTokenIdMap(1)), 2, "downcast: slot 1 cleared");
    }
}
