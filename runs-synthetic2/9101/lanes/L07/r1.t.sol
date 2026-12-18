// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9101_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Owner sets up payment token and a fixed create-agent cost
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        address attacker = address(0xA77AC4);
        address feeWallet = blueprint.feeCollectionWalletAddress();
        _victim(feeWallet);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        // Fund attacker and approve the protocol to pull the fixed cost
        mockToken.mint(attacker, 100e18);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), 100e18);

        // Attacker creates an agent with a fresh projectId
        bytes32 pid = keccak256("attacker-project");
        vm.prank(attacker);
        blueprint.createAgentWithToken(pid, "base64Proposal", address(0), "serverURL", address(mockToken));

        // Harmful outcome claimed: protocol undercharges (receives less than intended cost).
        // Since BlueprintCore reads no price oracle and charges the fixed owner-set amount,
        // the fee wallet receives exactly 100e18 and this assertion fails.
        uint256 received = mockToken.balanceOf(feeWallet);
        assertLt(received, 100e18, "protocol did not undercharge");
    }
}
