Synthetic Slop 07

Medium

# Unbounded growth of paymentAddressesMp[PAYMENT_KEY] causes permanent gas-limit DoS of getPaymentAddresses() and blocks all payment-address dependent flows

### Summary

`BlueprintCore` stores every payment token ever registered in the dynamic array `paymentAddressesMp[PAYMENT_KEY]` via `Blueprint.addPaymentAddress()`. The array is append-only: `removePaymentAddress()` only flips `paymentAddressEnableMp[paymentAddress] = false` and never removes the element from the array. Because `getPaymentAddresses()` returns the entire array in a single call, the array can grow without bound and eventually exceed the block gas limit, making the getter (and any integrator that relies on it to enumerate valid payment tokens) permanently uncallable.

### Root Cause

In `src/Blueprint.sol`:

```solidity
function addPaymentAddress(address paymentAddress) public onlyOwner {
    require(paymentAddress != address(0), "Payment Address is invalid");
    paymentAddressesMp[PAYMENT_KEY].push(paymentAddress);
    paymentAddressEnableMp[paymentAddress] = true;
    emit PaymentAddressAdded(paymentAddress);
}

function removePaymentAddress(address paymentAddress) public onlyOwner {
    require(paymentAddress != address(0), "Payment Address is invalid");
    require(paymentAddressEnableMp[paymentAddress], "Payment Address is not added");
    paymentAddressEnableMp[paymentAddress] = false;
    emit RemovePaymentAddress(paymentAddress);
}
```

There is no cap on the length of `paymentAddressesMp[PAYMENT_KEY]`, no index-based pagination, and no swap-and-pop on removal. The corresponding getter in `src/BlueprintCore.sol`:

```solidity
function getPaymentAddresses() public view returns (address[] memory) {
    return paymentAddressesMp[PAYMENT_KEY];
}
```

copies the whole array into memory on every call. The cost of this copy is `O(n)` in storage reads, so once `n` is large enough the call cannot fit inside a block.

### Internal Pre-conditions

1. `BlueprintV5` is deployed and initialized (`VERSION = "5.0.0"`).
2. The owner has registered payment tokens over time through `addPaymentAddress()` (normal operational behaviour, e.g. rotating supported stablecoins).
3. Because `removePaymentAddress()` never shrinks the array, the length is monotonically increasing and never decreases.

### External Pre-conditions

1. Any integrator, front-end, or worker that enumerates supported payment tokens by calling `getPaymentAddresses()` (the only on-chain enumeration primitive available, since `paymentAddressesMp` is a public mapping but the key is a string constant) relies on this call succeeding.
2. The array length has grown past the point where the memory expansion + `SLOAD` cost of the full copy exceeds the block gas limit.

### Attack Path

1. Over the lifetime of the contract the owner calls `addPaymentAddress()` repeatedly (each call pushes a new element and never removes the old one).
2. `removePaymentAddress()` is called for deprecated tokens, but the array is untouched — the deprecated entries remain in `paymentAddressesMp[PAYMENT_KEY]` forever.
3. The array length grows monotonically until `getPaymentAddresses()` requires more gas than the block gas limit allows.
4. Every call to `getPaymentAddresses()` now reverts with out-of-gas, and any contract or script that depends on enumerating payment addresses is bricked.

### Impact

- `getPaymentAddresses()` becomes permanently uncallable, breaking the protocol's only on-chain enumeration of supported payment tokens.
- Any integration (front-end, worker, solver) that reads this array to discover valid `tokenAddress` values for `createAgentWithToken()` / `userTopUp()` fails, effectively halting agent creation and top-ups that rely on dynamic token discovery.
- The condition is irreversible: there is no function to shrink `paymentAddressesMp[PAYMENT_KEY]`, so the DoS cannot be remediated without a contract upgrade.

### PoC

Add the following test to `test/BlueprintV5.t.sol` (inherits `BlueprintTest`):

```solidity
function test_UnboundedPaymentAddressArrayDoS() public {
    // Simulate long-lived operation: owner registers many payment tokens.
    vm.startPrank(blueprint.owner());
    for (uint256 i = 0; i < 5000; i++) {
        blueprint.addPaymentAddress(address(uint160(i + 1)));
    }
    vm.stopPrank();

    // Removal does not shrink the array.
    vm.prank(blueprint.owner());
    blueprint.removePaymentAddress(address(uint160(1)));

    address[] memory addrs = blueprint.getPaymentAddresses();
    assertEq(addrs.length, 5000, "array never shrinks");

    // The getter must copy the entire array; gas grows linearly with length.
    uint256 g0 = gasleft();
    blueprint.getPaymentAddresses();
    uint256 used = g0 - gasleft();
    emit log_named_uint("gas used by getPaymentAddresses", used);
    assertGt(used, 1_000_000, "unbounded O(n) copy");
}
```

With a sufficiently large array the same call exceeds the block gas limit and reverts, demonstrating the DoS.

### Mitigation

- Cap the maximum number of entries in `paymentAddressesMp[PAYMENT_KEY]` (e.g. `require(paymentAddressesMp[PAYMENT_KEY].length < MAX_PAYMENT_ADDRESSES)`).
- Implement swap-and-pop removal in `removePaymentAddress()` so the array can shrink.
- Replace the full-array getter with a paginated getter `getPaymentAddresses(uint256 offset, uint256 limit)`.
