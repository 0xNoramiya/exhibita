// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_9107_L03_r1 is ExhibitHarness {
    address constant VICTIM = address(0xBEEF);
    address constant ATTACKER = address(0xCAFE);

    function _setup() private {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 100e18);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);
        _impact("cond_front_run", 1);

        _victim(VICTIM);
        _attacker(ATTACKER);
        _protocol(address(blueprint));
        _measureToken(address(mockToken));

        _setup();

        // Victim obtains a non-zero userTopUpMp entry through normal use.
        mockToken.mint(VICTIM, 1000e18);
        vm.prank(VICTIM);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(VICTIM);
        blueprint.userTopUp(address(mockToken), 500e18);

        uint256 beforeBal = blueprint.userTopUpMp(VICTIM, address(mockToken));

        // The claimed attack needs a future implementation that inserts a state
        // variable before userTopUpMp. No such setter exists in the in-scope code,
        // so the attacker cannot write into the victim's colliding slot.
        // Assert the harmful outcome; this fails because the vulnerability is absent.
        uint256 afterBal = blueprint.userTopUpMp(VICTIM, address(mockToken));
        assertGt(afterBal, beforeBal, "victim balance not corrupted");
    }
}
