// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_256_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // mockToken was never added via addPaymentAddress in setUp,
        // so paymentAddressEnableMp[mockToken] == false.
        // Hypothesis: owner path writes an orphan cost entry anyway.
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        uint256 cost = blueprint.paymentOpCostMp(address(mockToken), "create_agent");
        assertEq(cost, 100e18, "orphan cost entry not written");
    }
}
