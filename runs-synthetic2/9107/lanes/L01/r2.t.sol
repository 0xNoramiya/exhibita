// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9107_L01_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        // Admin enables payment tokens
        MockERC20 token2 = new MockERC20();
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.addPaymentAddress(address(token2));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setCreateAgentTokenCost(address(token2), 100e18);

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _victim(address(0xBEEF));
        _protocol(address(blueprint));

        // Attacker seeds 1 wei for every enabled payment address
        mockToken.mint(attacker, 10);
        token2.mint(attacker, 10);

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        token2.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), 1);
        blueprint.userTopUp(address(token2), 1);
        vm.stopPrank();

        // The claim requires a future implementation that inserts a state variable
        // before userTopUpMp. No such implementation exists in the in-scope code,
        // and the owner cannot be tricked into deploying one through real calls.
        // Without that upgrade, the credited balance remains 1 wei.
        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        assertGt(credited, 1e18, "no inflated balance: storage shift not demonstrated");
    }
}
