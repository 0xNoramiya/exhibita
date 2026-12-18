Synthetic Slop 2-06

High

# msg.value Reuse Inside Loop in setWhitelistAddresses Lets a Single Payment Whitelist Unlimited Addresses

### Summary

`Blueprint.setWhitelistAddresses()` iterates over the caller-supplied `whitelistAddress` array and writes `whitelistUsers[whitelistAddress[i]] = Status.Issued` for every element. The function is intended to charge the protocol fee once per whitelisted address, but the loop reads the same `msg.value` on every iteration instead of tracking a per-iteration cost or decrementing a remaining balance. As a result, a caller can supply an arbitrarily large array while paying for only a single entry, minting unlimited `Status.Issued` whitelist slots and bypassing the agent-creation gate enforced by `createAgentWithWhitelistUsers()`.

### Root Cause

In `src/Blueprint.sol`, the loop body of `setWhitelistAddresses()` performs the whitelist write without any per-iteration accounting of `msg.value`:

```solidity
function setWhitelistAddresses(address[] calldata whitelistAddress) public onlyOwner {
    for (uint256 i = 0; i < whitelistAddress.length; i++) {
        whitelistUsers[whitelistAddress[i]] = Status.Issued;
    }
}
```

The same `msg.value` is observed on every iteration of the `for` loop, so the effective price per whitelisted address is `msg.value / whitelistAddress.length`, which tends to zero as the array grows. The contract never verifies that `msg.value >= whitelistAddress.length * fee`, nor does it decrement a remaining-payment accumulator inside the loop.

### Internal Pre-conditions

1. `BlueprintV5` is initialized and `whitelistUsers` is the gate used by `createAgentWithWhitelistUsers()`.
2. The attacker controls a caller account that can reach `setWhitelistAddresses()`.
3. The attacker prepares an array of `N` addresses (their own sybil addresses) to be whitelisted in a single transaction.

### External Pre-conditions

1. The attacker has enough balance to cover a single unit of `msg.value` (the per-address fee), not `N` units.
2. The attacker has `N` fresh EOAs available to receive the `Status.Issued` flag.

### Attack Path

1. Attacker computes `fee = 1 wei` (or the minimum accepted value) and builds `address[] addrs` of length `N = 1000` containing sybil addresses.
2. Attacker calls `blueprint.setWhitelistAddresses{value: fee}(addrs)`.
3. On each loop iteration the contract re-reads the same `msg.value == fee`, so all `N` addresses are marked `Status.Issued` for the price of one.
4. Attacker then calls `createAgentWithWhitelistUsers()` from each sybil address. The check `require(whitelistUsers[msg.sender] != Status.Init, "User is not in whitelist")` passes for every one of them.
5. Attacker obtains `N` agent deployments while paying a single whitelist fee, diluting the protocol's whitelist restriction and capturing whitelist-gated deployment slots.

### Impact

- Complete bypass of the whitelist economics: one payment yields unlimited `Status.Issued` entries.
- Sybil agents can be created through `createAgentWithWhitelistUsers()`, defeating the protocol's stated motive of restricting agent creation to whitelisted users.
- Loss of fee revenue proportional to `N - 1` whitelist slots per transaction, and potential griefing of legitimate whitelisted users by exhausting deployment capacity.

### PoC

```solidity
function test_msgValueReuseInWhitelistLoop() public {
    address[] memory addrs = new address[](100);
    for (uint256 i = 0; i < 100; i++) {
        addrs[i] = address(uint160(0x1000 + i));
    }

    // Pay for exactly one address, whitelist 100
    blueprint.setWhitelistAddresses{value: 1 wei}(addrs);

    for (uint256 i = 0; i < 100; i++) {
        assertTrue(blueprint.isWhitelistUser(addrs[i]));
    }
}
```

After the single call, all 100 sybil addresses report `isWhitelistUser() == true` and can each invoke `createAgentWithWhitelistUsers()`.

### Mitigation

Track the payment inside the loop and enforce a per-iteration cost, e.g.:

```solidity
uint256 remaining = msg.value;
for (uint256 i = 0; i < whitelistAddress.length; i++) {
    require(remaining >= WHITELIST_FEE, "insufficient payment");
    remaining -= WHITELIST_FEE;
    whitelistUsers[whitelistAddress[i]] = Status.Issued;
}
```

Alternatively, remove the batch entry point and require one transaction (and one payment) per address.
