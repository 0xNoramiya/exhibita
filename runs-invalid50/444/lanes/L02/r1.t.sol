// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_444_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        address attacker = vm.addr(0xB0B);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        // Simulate accumulated ERC20 funds in the Blueprint contract
        mockToken.mint(address(blueprint), 100e18);
        uint256 balBefore = mockToken.balanceOf(address(blueprint));

        // Attacker attempts to use payWithERC20 as a withdrawal primitive
        vm.expectRevert();
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 100e18, address(blueprint), address(this));

        // Dust attempt
        vm.expectRevert();
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1e18, address(blueprint), address(this));

        // Funds remain locked
        assertEq(mockToken.balanceOf(address(blueprint)), balBefore, "funds should remain locked");
    }
}
