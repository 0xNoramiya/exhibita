// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9010_L08_r1 is ExhibitHarness {
    address constant ATTACKER = address(0xA77AC4E);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        mockToken.mint(ATTACKER, 1000e18);
        vm.prank(ATTACKER);
        mockToken.approve(address(blueprint), type(uint256).max);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(ATTACKER);
        _setup();

        address feeCollector = blueprint.feeCollectionWalletAddress();
        uint256 before = mockToken.balanceOf(feeCollector);

        // Attacker sends 1 wei top-up
        vm.prank(ATTACKER);
        blueprint.userTopUp(address(mockToken), 1);

        uint256 received = mockToken.balanceOf(feeCollector) - before;
        uint256 credited = blueprint.userTopUpMp(ATTACKER, address(mockToken));

        // Claimed bug: credited should be truncated below received.
        // In reality credited == received == 1, so this assertion fails.
        assertTrue(credited < received, "no truncation: credited equals received");
    }
}
