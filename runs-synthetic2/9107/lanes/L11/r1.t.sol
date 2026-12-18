// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9107_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_front_run", 1);

        address attacker = address(0xA77AC);
        _attacker(attacker);
        _protocol(address(blueprint));

        // Admin sets up payment token and create-agent cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Attacker does a 1 wei top-up as the claim describes
        mockToken.mint(attacker, 1);
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), 1);
        blueprint.userTopUp(address(mockToken), 1);
        vm.stopPrank();

        // Attacker attempts createAgentWithToken without paying the 100e18 cost,
        // relying on the claimed inflated userTopUpMp balance to satisfy payment.
        // In the real code, createAgentWithToken calls payWithERC20 -> safeTransferFrom,
        // which does NOT consult userTopUpMp, so this reverts.
        bool success;
        vm.startPrank(attacker);
        try blueprint.createAgentWithToken(
            bytes32(uint256(1)),
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        ) returns (bytes32) {
            success = true;
        } catch {
            success = false;
        }
        vm.stopPrank();

        assertTrue(success, "attacker could not create agent for free");
    }
}
