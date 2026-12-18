// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9106_L10_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address[] memory sybils = new address[](3);
        sybils[0] = address(0x1001);
        sybils[1] = address(0x1002);
        sybils[2] = address(0x1003);

        for (uint256 i = 0; i < sybils.length; i++) {
            assertFalse(blueprint.isWhitelistUser(sybils[i]), "already whitelisted");
        }

        // setWhitelistAddresses is non-payable, so no msg.value can be sent.
        // Call it plainly as the owner.
        vm.prank(address(this));
        blueprint.setWhitelistAddresses(sybils);

        for (uint256 i = 0; i < sybils.length; i++) {
            assertTrue(blueprint.isWhitelistUser(sybils[i]), "not whitelisted");
        }
    }
}

