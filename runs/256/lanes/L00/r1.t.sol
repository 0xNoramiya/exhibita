// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_256_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Realistic protocol setup by admin
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        address victim = address(0xBEEF);
        blueprint.addWhitelistAddress(victim);

        // Record state before attacker attempts
        uint256 costBefore = blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP());
        bool enabledBefore = blueprint.paymentAddressEnableMp(address(mockToken));
        uint256 topUpBefore = blueprint.userTopUpMp(victim, address(mockToken));

        address attacker = address(0xBAD);
        vm.startPrank(attacker);

        // Call all public mapping auto-getters directly
        blueprint.whitelistUsers(victim);
        blueprint.paymentAddressesMp(blueprint.PAYMENT_KEY(), 0);
        blueprint.paymentAddressEnableMp(address(mockToken));
        blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP());
        blueprint.userTopUpMp(victim, address(mockToken));

        // Attempt a low-level call using a getter selector with extra calldata
        bytes memory getterData = abi.encodeWithSignature(
            "paymentOpCostMp(address,string)", address(mockToken), blueprint.CREATE_AGENT_OP()
        );
        (bool getterOk,) = address(blueprint).call(getterData);
        assertTrue(getterOk, "getter call failed unexpectedly");

        // Attempt to call a privileged setter as attacker (should revert)
        (bool setterOk,) = address(blueprint).call(
            abi.encodeWithSignature("setCreateAgentTokenCost(address,uint256)", address(mockToken), 0)
        );
        assertFalse(setterOk, "attacker setter unexpectedly succeeded");

        vm.stopPrank();

        // Assert no state mutation occurred
        uint256 costAfter = blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP());
        bool enabledAfter = blueprint.paymentAddressEnableMp(address(mockToken));
        uint256 topUpAfter = blueprint.userTopUpMp(victim, address(mockToken));

        assertEq(costAfter, costBefore, "cost mutated");
        assertEq(enabledAfter, enabledBefore, "enabled mutated");
        assertEq(topUpAfter, topUpBefore, "topUp mutated");
    }
}
