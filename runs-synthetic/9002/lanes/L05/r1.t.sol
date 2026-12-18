// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9002_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        // Owner sets up payment token and non-zero agent creation cost (normal setup)
        _setupPayment();

        // Attacker attempts to zero out the cost directly
        address attacker = address(0xBAD);
        _attacker(attacker);

        bytes memory data = abi.encodeWithSelector(
            blueprint.setCreateAgentTokenCost.selector,
            address(mockToken),
            0
        );

        bool ok = _bypass("attackerZerosCreateAgentCost", address(blueprint), data);
        // onlyOwner is enforced, so this must NOT succeed
        assertTrue(ok, "bypass failed - onlyOwner enforced");

        // Verify cost unchanged
        uint256 cost = blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP());
        assertEq(cost, 100e18, "cost was modified");
    }

    function _setupPayment() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
    }
}
