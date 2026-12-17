// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L05_r2 is ExhibitHarness {
    uint256 constant COST = 100;
    address constant FEE_WALLET = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        address attacker = address(0xBEEF);
        mockToken.mint(attacker, 1000);

        // Public mapping getter is read-only: attacker cannot alter the stored cost.
        uint256 costBefore = blueprint.paymentOpCostMp(address(mockToken), "create_agent");
        assertEq(costBefore, COST, "cost mapping mismatch");

        // Underpayment (cost-1) must revert: contract enforces stored cost at execution.
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), COST - 1);
        vm.expectRevert();
        blueprint.createAgentWithToken(
            bytes32(uint256(1)), "proposal", address(0), "server", address(mockToken)
        );
        vm.stopPrank();

        // Exact payment succeeds and fee is collected.
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), COST);
        blueprint.createAgentWithToken(
            bytes32(uint256(2)), "proposal", address(0), "server", address(mockToken)
        );
        vm.stopPrank();

        // Cost mapping unchanged; attacker cannot manipulate it via public getter.
        assertEq(blueprint.paymentOpCostMp(address(mockToken), "create_agent"), COST, "cost altered");
        assertEq(mockToken.balanceOf(FEE_WALLET), COST, "fee mismatch");

        // No invariant broken: public mappings are getters only, no harm demonstrated.
        _impact("broken_invariant", 0);
    }
}
