// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_583_L06_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Normal owner setup: enable payment token and set a realistic cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _victim(attacker);

        // Attacker holds only dust
        mockToken.mint(attacker, 1);

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), 1);
        uint256 balBefore = blueprint.userTopUpMp(attacker, address(mockToken));
        blueprint.userTopUp(address(mockToken), 1);
        uint256 balAfter = blueprint.userTopUpMp(attacker, address(mockToken));
        vm.stopPrank();

        // If a storage collision inflated the credited balance, balAfter >> 1.
        // On the real in-scope code there is no upgrade/collision, so this fails.
        assertGt(balAfter, 1e18, "no balance inflation via collision");
        assertEq(balAfter, balBefore + 1, "unexpected credit");
    }
}

