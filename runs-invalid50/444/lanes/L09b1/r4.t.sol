// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_444_L09b1_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("admin_action", 1);
        _impact("victim_mistake", 1);

        address victim = address(0xBEEF);
        _victim(victim);
        _protocol(address(blueprint));

        _setupPayment();
        uint256 lockedBefore = _sendLockedFunds(victim);

        // Admin redirects fee wallet and triggers a fee-charging path.
        // This tests whether the admin setter is an indirect withdrawal
        // mechanism for funds already sitting in the contract.
        _adminRedirectAndTrigger(victim);

        // HARM: locked funds remain permanently stuck in the contract.
        // If a withdrawal path existed, the owner could have drained them
        // and this assertion would fail.
        uint256 lockedAfter = mockToken.balanceOf(address(blueprint));
        assertEq(lockedAfter, lockedBefore, "funds still locked - no withdrawal path");
        _impact("broken_invariant", 1);
        _impact("locked_funds", lockedAfter);
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function _sendLockedFunds(address victim) private returns (uint256) {
        mockToken.mint(victim, 1000e18);
        vm.prank(victim);
        mockToken.transfer(address(blueprint), 500e18);
        return mockToken.balanceOf(address(blueprint));
    }

    function _adminRedirectAndTrigger(address victim) private {
        blueprint.setFeeCollectionWalletAddress(address(0xCAFE));
        vm.startPrank(victim);
        mockToken.approve(address(blueprint), 100e18);
        blueprint.createAgentWithToken(projectId, "proposal", address(0), "url", address(mockToken));
        vm.stopPrank();
    }
}
