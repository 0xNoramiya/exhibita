// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_212_L05_r1 is ExhibitHarness {
    address internal user;
    bytes32 internal pid;

    function setupPayment() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 50e18);
    }

    function setupUser() internal {
        user = vm.addr(0xA11CE);
        mockToken.mint(user, 1000e18);
        vm.prank(user);
        mockToken.approve(address(blueprint), type(uint256).max);
        _victim(user);
        _attacker(user);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
    }

    function topUpAndCreate() internal {
        vm.prank(user);
        blueprint.userTopUp(address(mockToken), 500e18);

        pid = keccak256("topup-strand-project");
        vm.prank(user);
        blueprint.createAgentWithToken(
            pid,
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        );
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        setupPayment();
        setupUser();
        topUpAndCreate();

        // The top-up credit is never consumed by createAgentWithToken.
        uint256 credit = blueprint.userTopUpMp(user, address(mockToken));
        assertEq(credit, 500e18, "top-up credit should remain stranded");

        // User paid 500e18 top-up + 100e18 fresh create cost = 600e18 total.
        uint256 bal = mockToken.balanceOf(user);
        assertEq(bal, 400e18, "user should have paid twice");
    }
}
