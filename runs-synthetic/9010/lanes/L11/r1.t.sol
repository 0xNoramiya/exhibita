// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9010_L11_r1 is ExhibitHarness {
    address internal attacker;

    function _setup() private {
        attacker = address(0xA77AC4);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(attacker, 1000);
        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _setup();
        _victim(attacker);
        _attacker(attacker);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));
        _impact("token_decimals", 18);

        // Interleave dust top-ups with a spend-like call (createAgentWithToken) to test
        // whether the claimed truncation remainder accumulates across ordering.
        uint256 n = 5;
        for (uint256 i = 0; i < n; i++) {
            vm.prank(attacker);
            blueprint.userTopUp(address(mockToken), 1);
        }

        // Claimed harm: userTopUpMp should be truncated below the amount transferred.
        // In reality it is credited exactly (no division anywhere), so this assertion fails.
        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        assertLt(credited, n, "no truncation: credited equals transferred");
    }
}
