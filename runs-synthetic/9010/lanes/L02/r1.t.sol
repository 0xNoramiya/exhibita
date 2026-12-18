// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9010_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attackerA = address(0xA11CE1);
        address attackerB = address(0xA11CE2);
        _attacker(attackerA);
        _attacker(attackerB);

        // Admin enables mockToken as a payment address.
        blueprint.addPaymentAddress(address(mockToken));

        // Fund both attackers with the same total amount.
        mockToken.mint(attackerA, 1000);
        mockToken.mint(attackerB, 1000);

        vm.prank(attackerA);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(attackerB);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Case A: single large top-up of 1000 wei.
        vm.prank(attackerA);
        blueprint.userTopUp(address(mockToken), 1000);
        uint256 creditedA = blueprint.userTopUpMp(attackerA, address(mockToken));

        // Case B: 1000 dust calls of 1 wei each (same total).
        for (uint256 i = 0; i < 1000; i++) {
            vm.prank(attackerB);
            blueprint.userTopUp(address(mockToken), 1);
        }
        uint256 creditedB = blueprint.userTopUpMp(attackerB, address(mockToken));

        // Claimed per-call truncation would make dust calls credit strictly less.
        // userTopUp has no division, so creditedB == creditedA == 1000 and this fails.
        assertLt(creditedB, creditedA, "no truncation: dust calls credited same as large");
    }
}
