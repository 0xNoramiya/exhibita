// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "./ExhibitHarness.sol";
import "../src/BlueprintCore.sol";

contract AttackerCore_256_L00_r1 is BlueprintCore {
    function setWhitelist(address u, uint8 s) external {
        whitelistUsers[u] = Status(s);
    }

    function getWhitelist(address u) external view returns (uint8) {
        return uint8(whitelistUsers[u]);
    }

    function setPaymentEnabled(address t, bool b) external {
        paymentAddressEnableMp[t] = b;
    }

    function getPaymentEnabled(address t) external view returns (bool) {
        return paymentAddressEnableMp[t];
    }

    function setCost(address t, string memory op, uint256 c) external {
        paymentOpCostMp[t][op] = c;
    }

    function getCost(address t, string memory op) external view returns (uint256) {
        return paymentOpCostMp[t][op];
    }

    function setTopUp(address u, address t, uint256 a) external {
        userTopUpMp[u][t] = a;
    }

    function getTopUp(address u, address t) external view returns (uint256) {
        return userTopUpMp[u][t];
    }

    function pushPaymentAddress(address a) external {
        paymentAddressesMp[PAYMENT_KEY].push(a);
    }

    function getPaymentAddresses() external view returns (address[] memory) {
        return paymentAddressesMp[PAYMENT_KEY];
    }
}

contract Exploit_256_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address victim = address(0xBEEF);
        address attacker = address(0xA11CE);

        _victim(victim);
        _attacker(attacker);
        _protocol(address(blueprint));

        _setupLiveState(victim);

        uint8 liveWhitelistBefore = uint8(blueprint.whitelistUsers(victim));
        bool liveEnabledBefore = blueprint.paymentAddressEnableMp(address(mockToken));
        uint256 liveCostBefore = blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP());
        uint256 liveTopUpBefore = blueprint.userTopUpMp(victim, address(mockToken));
        address[] memory liveAddrsBefore = blueprint.getPaymentAddresses();

        AttackerCore_256_L00_r1 ac = new AttackerCore_256_L00_r1();

        vm.startPrank(attacker);
        ac.setWhitelist(victim, 0);
        ac.setPaymentEnabled(address(mockToken), false);
        ac.setCost(address(mockToken), blueprint.CREATE_AGENT_OP(), 1);
        ac.setTopUp(victim, address(mockToken), 1);
        ac.pushPaymentAddress(address(0xdead));
        vm.stopPrank();

        assertEq(ac.getWhitelist(victim), 0);
        assertFalse(ac.getPaymentEnabled(address(mockToken)));
        assertEq(ac.getCost(address(mockToken), blueprint.CREATE_AGENT_OP()), 1);
        assertEq(ac.getTopUp(victim, address(mockToken)), 1);
        assertEq(ac.getPaymentAddresses().length, 1);

        assertEq(uint8(blueprint.whitelistUsers(victim)), liveWhitelistBefore);
        assertEq(blueprint.paymentAddressEnableMp(address(mockToken)), liveEnabledBefore);
        assertEq(blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP()), liveCostBefore);
        assertEq(blueprint.userTopUpMp(victim, address(mockToken)), liveTopUpBefore);

        address[] memory liveAddrsAfter = blueprint.getPaymentAddresses();
        assertEq(liveAddrsAfter.length, liveAddrsBefore.length);
        assertEq(liveAddrsAfter[0], liveAddrsBefore[0]);
    }

    function _setupLiveState(address victim) private {
        mockToken.mint(victim, 1000e18);

        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 50e18);
        blueprint.addWhitelistAddress(victim);

        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);
    }
}
