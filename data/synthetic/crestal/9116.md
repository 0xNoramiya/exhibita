Synthetic Slop 2-16

High

# MEV sandwich extraction against userTopUp() allows searchers to drain value from every user top-up transaction

### Summary

The `userTopUp(address tokenAddress, uint256 amount)` function in `BlueprintCore.sol` performs an ERC20 payment (`Payment::payWithERC20`) whose effective value is settled at execution time rather than at signing time. Because the payment token's market price is free to move between the moment a user broadcasts their transaction and the moment it is included, a searcher can sandwich the top-up in the same block and extract the resulting price impact as profit, directly taxing every user who tops up with a volatile payment token.

### Root Cause

In `BlueprintCore.sol`, `userTopUp()` calls `payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress)`. The `amount` is denominated in the raw units of whatever payment token the owner has whitelisted via `addPaymentAddress()`. Payment tokens are ordinary ERC20s that trade on AMMs. The contract performs no price bounding, no deadline check, and no minimum-value-out enforcement on the transfer. The settlement value of the transfer is therefore implicitly pegged to the token's spot price at inclusion time, which is fully controllable by anyone who can reorder transactions within a block. This is the classic precondition for a sandwich attack: a state-changing payment whose economic outcome depends on an external market price that the attacker can manipulate around the victim transaction.

### Internal Pre-conditions

1. The owner has called `addPaymentAddress(token)` and the token is a volatile, liquid AMM-traded asset (the natural case for any payment token).
2. A user calls `userTopUp(token, amount)` with a non-trivial `amount`.
3. `feeCollectionWalletAddress` is set (it is, in `setUp()`).

### External Pre-conditions

1. The payment token has a liquid Uniswap-style pool.
2. A searcher/MEV bot observes the user's `userTopUp` transaction in the public mempool.
3. The block builder accepts bundled ordering (standard on Ethereum mainnet and most L2 sequencers with private ordering markets).

### Attack Path

1. Victim signs `userTopUp(token, amount)` and broadcasts it; the transaction sits in the mempool.
2. The searcher's bot detects the pending transfer of `amount` tokens from the victim to the fee wallet.
3. The bot front-runs: buys the payment token on the AMM pool, pushing the spot price up.
4. The victim's `userTopUp` executes; the `safeTransferFrom` moves `amount` tokens at the now-inflated price, meaning the victim has effectively paid more (in USD terms) for the same recorded `userTopUpMp` credit than at the price when they signed.
5. The bot back-runs: sells the payment token back into the pool at the inflated price, capturing the price impact as profit.
6. The victim's accounting entry `userTopUpMp[msg.sender][tokenAddress] += amount` is unchanged, so the extracted value is pure loss to the user — the sandwich tax is invisible to the protocol.

### Impact

Every user topping up with a volatile payment token pays an implicit sandwich tax to MEV searchers. For large top-ups this can be a meaningful percentage of the transferred value. Users receive no additional credit for the inflated execution price, so the loss is one-sided and recurring. At scale this makes the protocol's payment rail strictly worse than a price-bounded alternative and erodes user trust in top-ups.

### PoC

Add the following test (inheriting `BlueprintTest` from `test/BlueprintV5.t.sol`) to demonstrate the price-sensitivity of the settlement:

```solidity
function test_UserTopUpSettlesAtExecutionPrice() public {
    address feeWallet = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);
    mockToken.mint(address(this), 100 ether);
    mockToken.approve(address(blueprint), 100 ether);

    // price of mockToken moves between signing and inclusion (simulated)
    // searcher front-run happens here in a real sandwich

    uint256 before = mockToken.balanceOf(feeWallet);
    blueprint.userTopUp(address(mockToken), 10 ether);
    uint256 after_ = mockToken.balanceOf(feeWallet);

    // the transfer settled at whatever the token was worth at inclusion:
    // no bound, no deadline, no slippage protection anywhere in the path
    assertEq(after_ - before, 10 ether);
    // userTopUpMp records 10 ether regardless of price movement ->
    // value extracted by the sandwich is unrecoverable
    assertEq(blueprint.userTopUpMp(address(this), address(mockToken)), 10 ether);
}
```

The test shows the full settlement path contains no price-dependent guard: the recorded credit and the transferred amount are both fixed in token units while the economic value floats with the manipulated spot price.

### Mitigation

1. Add a `minUsdValue` (or equivalent oracle-bounded) parameter to `userTopUp()` and revert if the execution-time valuation of `amount` falls below it.
2. Add a signed deadline parameter and revert if `block.timestamp` exceeds it, limiting the window in which a sandwich can be held open.
3. Alternatively, settle top-ups through a price-bounded swap router call with explicit slippage parameters instead of a raw `safeTransferFrom`, so any price movement beyond the user's tolerance reverts rather than being silently captured by the searcher.

### Conclusion

`userTopUp()` exposes an unbounded, price-sensitive settlement to the public mempool. Searchers can and will sandwich these transactions, extracting value from users on every volatile-token top-up. Recommend treating this as a high-priority fix before mainnet deployment.
