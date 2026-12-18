// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9011_L09_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        MockERC721 maliciousNFT = new MockERC721();
        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Claim: a non-owner attacker can call setNFTContractAddress to silently
        // repoint the NFT contract to a malicious one.
        // setNFTContractAddress is onlyOwner, so a non-owner call must revert.
        vm.prank(attacker);
        (bool success,) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.setNFTContractAddress.selector, address(maliciousNFT))
        );
        assertTrue(success, "attacker cannot repoint NFT contract - claim invalid");
    }
}
