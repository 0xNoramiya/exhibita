// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_444_L09b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);
        _impact("victim_mistake", 1);

        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        _setupPayment();

        // Victim accidentally sends tokens directly to the contract (locked funds)
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.transfer(address(blueprint), 500e18);
        uint256 lockedBefore = mockToken.balanceOf(address(blueprint));
        assertEq(lockedBefore, 500e18, "setup: locked balance");

        // Admin redirects fee wallet to attacker-controlled address
        blueprint.setFeeCollectionWalletAddress(attacker);

        // Victim triggers fee-charging path
        vm.startPrank(victim);
        mockToken.approve(address(blueprint), 100e18);
        blueprint.createAgentWithToken(projectId, "proposal", address(0), "url", address(mockToken));
        vm.stopPrank();

        // Fee routed to new fee wallet (normal admin behavior)
        assertEq(mockToken.balanceOf(attacker), 100e18, "fee routed to new wallet");

        // HARM: locked funds remain permanently stuck in the contract.
        // The fee-wallet redirect is NOT a withdrawal mechanism for locked funds.
        uint256 lockedAfter = mockToken.balanceOf(address(blueprint));
        assertEq(lockedAfter, lockedBefore, "locked funds unchanged - no withdrawal path");

        // Register the broken invariant: funds sent to the contract are permanently locked.
        _impact("broken_invariant", 1);
        _impact("locked_funds", lockedAfter);
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }
}

