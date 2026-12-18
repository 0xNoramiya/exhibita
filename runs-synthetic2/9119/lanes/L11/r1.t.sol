// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9119_L11_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);
    address constant FEE_WALLET = address(0xFEE);

    function exploit() internal override {
        _attacker(ATTACKER);
        _impact("token_decimals", 18);

        // Admin setup: enable token, set fee wallet and create-agent cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setFeeCollectionWalletAddress(FEE_WALLET);

        // Fund attacker and approve protocol for normal top-ups.
        mockToken.mint(ATTACKER, 1_000e18);
        vm.startPrank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.stopPrank();

        // Inflate Blueprint and fee-wallet balances with direct donations.
        mockToken.mint(address(blueprint), 1_000_000e18);
        mockToken.mint(FEE_WALLET, 1_000_000e18);

        // First probe: tiny top-up while contract balance is huge.
        vm.prank(ATTACKER);
        blueprint.userTopUp(address(mockToken), 1);
        uint256 credit = blueprint.userTopUpMp(ATTACKER, address(mockToken));
        assertEq(credit, 1, "credit must equal paid amount, not inflated balance");

        // Second probe: donate more, then top up a normal amount.
        mockToken.mint(address(blueprint), 5_000_000e18);
        vm.prank(ATTACKER);
        blueprint.userTopUp(address(mockToken), 100e18);
        credit = blueprint.userTopUpMp(ATTACKER, address(mockToken));
        assertEq(credit, 100e18 + 1, "credit must be sum of paid amounts only");

        // Fee wallet must receive exactly the amounts paid, nothing inflated.
        assertEq(
            mockToken.balanceOf(FEE_WALLET),
            1_000_000e18 + 100e18 + 1,
            "fee wallet must not receive inflated donation"
        );
    }
}
