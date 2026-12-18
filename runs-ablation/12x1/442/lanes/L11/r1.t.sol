// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_442_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);
        address otherSpender = address(0xCAFE);

        mockToken.mint(victim, 1000e18);

        // Case 1: victim approved a DIFFERENT spender, not the Payment/Blueprint contract
        vm.prank(victim);
        mockToken.approve(otherSpender, 1000e18);

        _attacker(attacker);

        vm.prank(attacker);
        (bool ok1,) = address(blueprint).call(
            abi.encodeWithSignature(
                "payWithERC20(address,uint256,address,address)",
                address(mockToken), 1000e18, victim, attacker
            )
        );
        assertFalse(ok1, "negative control failed: attack succeeded despite wrong spender");
        assertEq(mockToken.balanceOf(victim), 1000e18, "victim balance changed");

        // Case 2: victim approved Payment then revoked
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), 0);

        vm.prank(attacker);
        (bool ok2,) = address(blueprint).call(
            abi.encodeWithSignature(
                "payWithERC20(address,uint256,address,address)",
                address(mockToken), 1000e18, victim, attacker
            )
        );
        assertFalse(ok2, "negative control failed: attack succeeded despite revoked allowance");
        assertEq(mockToken.balanceOf(victim), 1000e18, "victim balance changed");
    }
}
