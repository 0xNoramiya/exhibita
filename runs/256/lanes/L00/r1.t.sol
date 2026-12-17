// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_256_L00_r1 is ExhibitHarness {
    address constant WL_USER = address(0xBEEF);
    address constant ATTACKER = address(0xA77AC);

    function _setup() private {
        mockToken.mint(address(this), 1000e18);
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 50e18);
        blueprint.addWhitelistAddress(WL_USER);
    }

    function exploit() internal override {
        _impact("token_decimals", 18);
        _setup();

        bool enabledBefore = blueprint.paymentAddressEnableMp(address(mockToken));
        uint256 costBefore = blueprint.paymentOpCostMp(address(mockToken), "create_agent");
        bool wlBefore = blueprint.isWhitelistUser(WL_USER);

        // Attacker calls the auto-generated public mapping getters.
        vm.startPrank(ATTACKER);
        blueprint.whitelistUsers(WL_USER);
        blueprint.paymentAddressEnableMp(address(mockToken));
        blueprint.paymentOpCostMp(address(mockToken), "create_agent");
        blueprint.userTopUpMp(ATTACKER, address(mockToken));
        blueprint.paymentAddressesMp("payment_key", 0);
        vm.stopPrank();

        // Harmful outcome would be a state change; assert it changed.
        // Public getters are read-only, so these assertions fail => no vulnerability.
        assertTrue(blueprint.paymentAddressEnableMp(address(mockToken)) != enabledBefore, "enablement unchanged");
        assertTrue(blueprint.paymentOpCostMp(address(mockToken), "create_agent") != costBefore, "cost unchanged");
        assertTrue(blueprint.isWhitelistUser(WL_USER) != wlBefore, "whitelist unchanged");
    }
}
