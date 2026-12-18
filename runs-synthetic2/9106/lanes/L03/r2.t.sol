// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9106_L03_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);

        address[] memory sybils = new address[](5);
        for (uint256 i = 0; i < 5; i++) {
            sybils[i] = address(uint160(0x2000 + i));
        }

        // Attacker (non-owner) attempts to whitelist sybils directly.
        // setWhitelistAddresses is onlyOwner, so this must revert.
        bool ok = _bypass(
            "nonOwnerWhitelist",
            address(blueprint),
            abi.encodeWithSignature("setWhitelistAddresses(address[])", sybils)
        );

        // If the claimed vulnerability existed, this would succeed.
        assertTrue(ok, "attacker cannot call setWhitelistAddresses");
    }
}

