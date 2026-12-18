// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_511_L09_r1 is ExhibitHarness {
    address internal constant ALICE = address(0xA11CE1);
    uint256 internal constant AMOUNT = 100e18;

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        _victim(ALICE);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setupPayment();
        _aliceTopUp();
        _aliceDirectPay();

        assertEq(
            blueprint.userTopUpMp(ALICE, address(mockToken)),
            AMOUNT,
            "topup mapping was debited"
        );
        assertEq(mockToken.balanceOf(ALICE), 0, "alice did not pay twice");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
    }

    function _aliceTopUp() private {
        mockToken.mint(ALICE, AMOUNT * 2);

        vm.prank(ALICE);
        mockToken.approve(address(blueprint), type(uint256).max);

        vm.prank(ALICE);
        blueprint.userTopUp(address(mockToken), AMOUNT);

        assertEq(
            blueprint.userTopUpMp(ALICE, address(mockToken)),
            AMOUNT,
            "topup not recorded"
        );
    }

    function _aliceDirectPay() private {
        vm.prank(ALICE);
        blueprint.payWithERC20(
            address(mockToken),
            AMOUNT,
            ALICE,
            blueprint.feeCollectionWalletAddress()
        );
    }
}
