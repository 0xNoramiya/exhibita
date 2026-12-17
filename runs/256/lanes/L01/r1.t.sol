// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";
import "../src/BlueprintCore.sol";

contract FakeCore_256_L01_r1 is BlueprintCore {
    function trySet(address token) external {
        paymentAddressEnableMp[token] = true;
    }
}

contract Exploit_256_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Inheritance only affects the inheriting contract's own storage.
        FakeCore_256_L01_r1 fake = new FakeCore_256_L01_r1();
        fake.trySet(address(mockToken));
        assertTrue(fake.paymentAddressEnableMp(address(mockToken)), "fake own storage should change");
        assertFalse(blueprint.paymentAddressEnableMp(address(mockToken)), "protocol storage must not change");

        address attacker = address(0xBEEF);
        vm.startPrank(attacker);

        (bool ok1,) = address(blueprint).call(
            abi.encodeWithSelector(Blueprint.addPaymentAddress.selector, address(mockToken))
        );
        assertFalse(ok1, "addPaymentAddress must revert for non-owner");

        (bool ok2,) = address(blueprint).call(
            abi.encodeWithSelector(Blueprint.setCreateAgentTokenCost.selector, address(mockToken), 100e18)
        );
        assertFalse(ok2, "setCreateAgentTokenCost must revert for non-owner");

        (bool ok3,) = address(blueprint).call(
            abi.encodeWithSelector(Blueprint.addWhitelistAddress.selector, attacker)
        );
        assertFalse(ok3, "addWhitelistAddress must revert for non-owner");

        (bool ok4,) = address(blueprint).call(
            abi.encodeWithSelector(Blueprint.deleteWhitelistAddress.selector, attacker)
        );
        assertFalse(ok4, "deleteWhitelistAddress must revert for non-owner");

        vm.stopPrank();

        assertFalse(blueprint.paymentAddressEnableMp(address(mockToken)), "payment address remains disabled");
        assertEq(
            uint256(blueprint.whitelistUsers(attacker)),
            uint256(BlueprintCore.Status.Init),
            "whitelist remains Init"
        );
    }
}
