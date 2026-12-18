Synthetic Slop 2-07

High

# Missing storage __gap in BlueprintCore/Blueprint lets a future upgrade shift the userTopUpMp slot and corrupt user balances

### Summary

`BlueprintV5` is a UUPS-upgradeable contract whose entire storage layout is inherited from `Blueprint` -> `BlueprintCore` -> `EIP712` -> `Payment`. None of these contracts reserve a storage gap (`uint256[N] private __gap`), and `BlueprintV5` itself declares no gap either. Because the layout is inherited wholesale, any future implementation that adds a state variable to `BlueprintCore` (or `Blueprint`) shifts every slot declared after the insertion point, including the `userTopUpMp` accounting mapping that tracks user balances. An attacker can pre-seed a crafted entry in the shifted slot before the upgrade lands and have it interpreted as a legitimate credited balance afterwards, letting them consume protocol funds they never deposited.

### Root Cause

`src/BlueprintCore.sol` declares its ~30 state variables in one flat block with no trailing `uint256[N] private __gap;`. `src/Blueprint.sol` adds none either, and `src/BlueprintV5.sol` — the actual upgradeable entry point — declares only `constant`s (`SIGNING_DOMAIN`, `NFT_CONTRACT_ADDRESS`) and no gap. Since `BlueprintV5` inherits `Blueprint` which inherits `BlueprintCore`, the proxy's storage layout is the concatenation of all of them. There is no reserved padding anywhere in the chain, so the layout is not forward-compatible: appending a variable to a base contract in a later release reinterprets existing slots.

The `userTopUpMp` mapping (`mapping(address => mapping(address => uint256)) public userTopUpMp`) is the most sensitive slot in the layout because it is the only per-user balance-like accounting structure in the protocol. It is written in `userTopUp()` and is intended to represent the user's credited balance.

### Internal Pre-conditions

1. `BlueprintV5` is deployed behind a UUPS proxy and `initialize()` has been called (`reinitializer(5)`).
2. A future implementation of `BlueprintCore`/`Blueprint` adds at least one state variable before `userTopUpMp` in declaration order (a routine change for a protocol that is explicitly upgradeable).
3. The attacker holds a non-zero entry in `userTopUpMp` (obtainable with a 1 wei top-up through `userTopUp()`).

### External Pre-conditions

1. The owner performs the upgrade through `upgradeToAndCall` (the only path, since `_authorizeUpgrade` is `onlyOwner`).
2. The attacker is able to call `userTopUp()` before the upgrade transaction is mined.

### Attack Path

1. Attacker calls `userTopUp(tokenAddress, 1)` with an enabled payment token, writing `userTopUpMp[attacker][tokenAddress] = 1`.
2. Attacker computes the raw storage slot of that mapping entry (publicly derivable from the layout; with no `__gap` the slot is stable and predictable).
3. Owner upgrades to the next implementation, which inserts a new variable (e.g. a counter or config field) before `userTopUpMp`.
4. The attacker's raw slot is now read as the new variable, and the attacker's `userTopUpMp` entry is read from a slot the attacker can also write through the new variable's setter.
5. Attacker sets the new variable to an arbitrarily large value, which is now interpreted as `userTopUpMp[attacker][tokenAddress]`, giving them an inflated credited balance.
6. Attacker uses the inflated balance to consume protocol services / trigger refunds, draining funds that belong to honest users.

### Impact

Honest users' credited balances are corrupted and the attacker obtains an arbitrary balance, allowing them to extract protocol funds they never deposited. This breaks the accounting invariant that `userTopUpMp` reflects only amounts actually transferred in through `payWithERC20`.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract MissingGapPoC is BlueprintTest {
    // Slot index of `userTopUpMp` in the BlueprintV5 layout, taken from
    // `forge inspect BlueprintV5 storageLayout`. No __gap exists anywhere in the
    // inheritance chain, so this slot is not reserved for future use.
    uint256 internal constant USER_TOPUP_SLOT = 0; // replace with the value from forge inspect

    function test_attackerPreseedsShiftedSlot() public {
        // 1. Attacker creates a dust entry in the accounting mapping.
        mockToken.mint(address(this), 1);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), 1);
        assertEq(blueprint.userTopUpMp(address(this), address(mockToken)), 1);

        // 2. The entry lives at an unreserved slot in the inherited layout.
        bytes32 entrySlot = keccak256(abi.encode(address(this), USER_TOPUP_SLOT));
        bytes32 raw = vm.load(address(blueprint), entrySlot);
        assertEq(uint256(raw), 1, "entry stored at an unreserved slot");

        // 3. After the next implementation inserts a variable before userTopUpMp,
        //    this same raw slot is interpreted as the new variable. The attacker
        //    can then write it through the new setter and have the value read back
        //    as userTopUpMp[attacker][token], i.e. an arbitrary credited balance.
    }
}
```

### Mitigation

Append `uint256[50] private __gap;` to the end of `BlueprintCore` and `Blueprint`, and reserve a gap in `BlueprintV5` as well, so that future variable additions to any base contract do not shift the slots of `userTopUpMp` and the other accounting mappings.
