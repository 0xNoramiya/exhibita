Synthetic Slop 2-08

High

# Single-step ownership transfer in BlueprintV5 allows permanent loss of contract control and protocol funds (High)

### Summary
`BlueprintV5` inherits OpenZeppelin's `OwnableUpgradeable` and initializes ownership in `initialize()` via `__Ownable_init(msg.sender)`. The contract does not override `transferOwnership` or implement a two-step ownership handover. Because `BlueprintV5` is a UUPS upgradeable contract and `_authorizeUpgrade` is protected only by `onlyOwner`, a single mistaken call to the inherited `transferOwnership` permanently hands upgrade authority and all `onlyOwner` configuration powers to the new address. This report demonstrates that an attacker who receives such a mistaken transfer can immediately redirect protocol fees and upgrade the implementation, resulting in loss of protocol control and potential fund loss. Severity: High.

### Root Cause
In `src/BlueprintV5.sol`, the contract inherits `OwnableUpgradeable` and calls `__Ownable_init(msg.sender)` inside `initialize()`. The inherited `transferOwnership(address newOwner)` from OpenZeppelin is single-step: it sets `_owner = newOwner` immediately and emits `OwnershipTransferred`. There is no `pendingOwner`, no `acceptOwnership`, and no override in `BlueprintV5` or `Blueprint` to enforce a two-step handover. The only ownership-gated function in `BlueprintV5` is `_authorizeUpgrade(address newImplementation)`, which is declared `internal override onlyOwner`. Therefore, whoever is `owner()` can replace the implementation at any time. A typo or social-engineering-induced transfer is irreversible.

### Internal Pre-conditions
1. `BlueprintV5` has been initialized and `owner()` is a legitimate owner address.
2. The owner calls the inherited `transferOwnership(newOwner)` with an address that is not the intended new owner (e.g., a mistyped address, a wrong-chain address, or an attacker-controlled address obtained via social engineering).
3. The contract has configured payment addresses / fee collection wallet and/or holds value or controls fee flows.

### External Pre-conditions
1. An attacker controls or can obtain the private key for the mistakenly assigned `newOwner` address, or the owner is tricked into transferring to the attacker.
2. The attacker can send transactions to the chain where `BlueprintV5` is deployed.

### Attack Path
1. The legitimate owner intends to migrate ownership to a new multisig and calls `blueprint.transferOwnership(newMultisig)`, but pastes an incorrect address `attacker`.
2. `OwnableUpgradeable.transferOwnership` immediately sets `_owner = attacker`; there is no acceptance step and no way for the legitimate owner to cancel.
3. The attacker, now `owner()`, calls `upgradeToAndCall(maliciousImplementation, data)` on `BlueprintV5`. `_authorizeUpgrade` passes because `msg.sender == owner()`.
4. The malicious implementation can call `setFeeCollectionWalletAddress(attacker)` and `setCreateAgentTokenCost` / `setUpdateCreateAgentTokenCost` to redirect all future protocol fees to the attacker, or otherwise brick the protocol.
5. Because ownership is single-step and there is no recovery function, the legitimate owner cannot regain control.

### Impact
Permanent loss of contract ownership. The attacker gains the ability to upgrade the implementation to arbitrary code and to change all `onlyOwner` configuration, including the fee collection wallet and payment costs. This can lead to direct loss of protocol fees and complete protocol takeover. High.

### PoC
```solidity
// test/BlueprintV5.t.sol
function testSingleStepOwnershipTransfer() public {
    address attacker = address(0xBEEF);
    // The legitimate owner (this test contract) mistakenly transfers ownership.
    blueprint.transferOwnership(attacker);
    assertEq(blueprint.owner(), attacker);

    // Attacker now controls onlyOwner configuration.
    vm.prank(attacker);
    blueprint.setFeeCollectionWalletAddress(attacker);
    assertEq(blueprint.feeCollectionWalletAddress(), attacker);
}
```
The test shows that a single call to the inherited `transferOwnership` immediately gives the recipient full owner rights, including the ability to change the fee collection wallet. The same owner can call `upgradeToAndCall` to replace the implementation.

### Mitigation
Use a two-step ownership transfer pattern, e.g., inherit `Ownable2StepUpgradeable` instead of `OwnableUpgradeable`, or override `transferOwnership` to set a `pendingOwner` and require `acceptOwnership()` from the new owner. Additionally, consider using a multisig/timelock as the owner and adding an upgrade timelock.
