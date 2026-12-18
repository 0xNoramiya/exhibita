// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_212_L11_r1 is ExhibitHarness {
    address internal user;

    function exploit() internal override {
        user = vm.addr(0xB0B);
        _victim(user);
        _attacker(user);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);
        _impact("cond_admin_action", 1);

        // Admin configures payment token and create-agent cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // User holds tokens and approves the protocol
        mockToken.mint(user, 1000e18);
        vm.prank(user);
        mockToken.approve(address(blueprint), type(uint256).max);

        // User tops up believing credit will be used for creation
        vm.prank(user);
        blueprint.userTopUp(address(mockToken), 100e18);
        assertEq(blueprint.userTopUpMp(user, address(mockToken)), 100e18, "topup not credited");

        // User creates agent; protocol pulls fresh tokens instead of using credit
        vm.prank(user);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "https://server",
            address(mockToken)
        );

        // Harmful outcome: top-up credit remains unused and user paid twice
        assertEq(blueprint.userTopUpMp(user, address(mockToken)), 100e18, "topup credit was consumed");
        assertEq(mockToken.balanceOf(user), 800e18, "user did not pay twice");
    }
}
