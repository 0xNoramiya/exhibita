// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract DerivedCore_256_L01_r1 is BlueprintCore {
    function poke(address token) external {
        whitelistUsers[msg.sender] = Status.Issued;
        paymentAddressesMp[PAYMENT_KEY].push(token);
        paymentAddressEnableMp[token] = true;
        paymentOpCostMp[token][CREATE_AGENT_OP] = 1234;
        userTopUpMp[msg.sender][token] = 5678;
    }

    function getWhitelist(address user) external view returns (uint8) {
        return uint8(whitelistUsers[user]);
    }

    function getCost(address token) external view returns (uint256) {
        return paymentOpCostMp[token][CREATE_AGENT_OP];
    }
}

contract Exploit_256_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        DerivedCore_256_L01_r1 derived = new DerivedCore_256_L01_r1();

        vm.prank(attacker);
        derived.poke(address(mockToken));

        // The derived contract's own storage is modified.
        assertEq(uint256(derived.getWhitelist(attacker)), 1, "derived whitelist not set");
        assertEq(derived.getCost(address(mockToken)), 1234, "derived cost not set");

        // The already-deployed BlueprintV5 storage is unaffected.
        assertEq(uint256(uint8(blueprint.whitelistUsers(attacker))), 0, "blueprint whitelist changed");
        assertFalse(blueprint.paymentAddressEnableMp(address(mockToken)), "blueprint token enabled");
        assertEq(blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP()), 0, "blueprint cost changed");
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), 0, "blueprint topup changed");
        assertEq(blueprint.getPaymentAddresses().length, 0, "blueprint payment addresses changed");
    }
}
