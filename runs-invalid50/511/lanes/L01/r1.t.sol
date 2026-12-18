// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_511_L01_r1 is ExhibitHarness {
    address internal alice = address(0xA11CE);

    function _setupPayment() internal {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 50e18);
    }

    function exploit() internal override {
        _victim(alice);
        _attacker(alice);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        _setupPayment();

        mockToken.mint(alice, 1000e18);
        vm.prank(alice);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Zero-value top-up must revert
        vm.prank(alice);
        vm.expectRevert("Amount must be greater than 0");
        blueprint.userTopUp(address(mockToken), 0);

        // Dust top-up succeeds and is recorded
        vm.prank(alice);
        blueprint.userTopUp(address(mockToken), 1);
        assertEq(blueprint.userTopUpMp(alice, address(mockToken)), 1, "dust top-up not recorded");

        // Realistic top-up
        vm.prank(alice);
        blueprint.userTopUp(address(mockToken), 100e18);
        assertEq(blueprint.userTopUpMp(alice, address(mockToken)), 100e18 + 1, "top-up not recorded");

        // Subsequent paid operation charges directly, never consuming the top-up credit
        bytes32 pid = keccak256("lock-check-project");
        vm.prank(alice);
        blueprint.createAgentWithToken(pid, "proposal", address(0), "url", address(mockToken));

        // The top-up credit remains untouched -> funds are locked/unusable
        assertEq(blueprint.userTopUpMp(alice, address(mockToken)), 100e18 + 1, "top-up credit was consumed");
    }
}
