// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L05_r1 is ExhibitHarness {
    uint256 constant COST = 100;

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        address attacker = address(0xBEEF);
        mockToken.mint(attacker, 1000);

        uint256 cost = blueprint.paymentOpCostMp(address(mockToken), "create_agent");
        assertEq(cost, COST, "cost mapping mismatch");

        // Underpayment: approve cost-1, call must revert
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), COST - 1);
        vm.expectRevert();
        blueprint.createAgentWithToken(
            bytes32(uint256(1)), "proposal", address(0), "server", address(mockToken)
        );
        vm.stopPrank();

        // Exact payment succeeds
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), COST);
        blueprint.createAgentWithToken(
            bytes32(uint256(2)), "proposal", address(0), "server", address(mockToken)
        );
        vm.stopPrank();

        // Cost mapping unchanged, exact fee collected
        assertEq(blueprint.paymentOpCostMp(address(mockToken), "create_agent"), COST, "cost altered");
        assertEq(mockToken.balanceOf(address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578)), COST, "fee mismatch");
    }
}
