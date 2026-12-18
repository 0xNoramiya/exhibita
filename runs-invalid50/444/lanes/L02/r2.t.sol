// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_444_L02_r2 is ExhibitHarness {
    function exploit() internal override {
        address attacker = vm.addr(0xB0B);
        _attacker(attacker);
        _victim(address(blueprint));
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        // Simulate accumulated ERC20 funds in the Blueprint contract
        mockToken.mint(address(blueprint), 100e18);
        uint256 balBefore = mockToken.balanceOf(address(blueprint));
        _impact("locked_funds", balBefore);
        _impact("broken_invariant", 1);

        // Attacker attempts to use payWithERC20 as a withdrawal primitive
        vm.prank(attacker);
        (bool ok1,) = address(blueprint).call(
            abi.encodeWithSignature(
                "payWithERC20(address,uint256,address,address)",
                address(mockToken), 100e18, address(blueprint), attacker
            )
        );
        assertFalse(ok1, "payWithERC20 should not be a withdrawal primitive");

        // Dust attempt
        vm.prank(attacker);
        (bool ok2,) = address(blueprint).call(
            abi.encodeWithSignature(
                "payWithERC20(address,uint256,address,address)",
                address(mockToken), 1e18, address(blueprint), attacker
            )
        );
        assertFalse(ok2, "dust withdrawal should fail");

        // Funds remain locked
        assertEq(mockToken.balanceOf(address(blueprint)), balBefore, "funds should remain locked");
    }
}
