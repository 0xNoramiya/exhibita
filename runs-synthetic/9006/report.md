Synthetic Slop 06

High

# Missing access control in `withdrawTopUpBalance()` allows anyone to drain all user top-up funds held by BlueprintCore

### Summary

`BlueprintCore` tracks user deposits in `userTopUpMp[user][token]` via `userTopUp()`, but the settlement path `withdrawTopUpBalance(address tokenAddress, uint256 amount)` performs no caller validation whatsoever. Any address can invoke it and specify an arbitrary `fromAddress`, causing `Payment::payWithERC20()` to pull the victim's entire approved balance to an attacker-controlled recipient. Because `payWithERC20` is a public helper that simply executes `safeTransferFrom(fromAddress, toAddress, amount)`, the missing `msg.sender == fromAddress` check in the withdrawal routine is directly exploitable.

### Root Cause

In `src/BlueprintCore.sol`, the top-up accounting is maintained as:

```solidity
mapping(address => mapping(address => uint256)) public userTopUpMp;

function userTopUp(address tokenAddress, uint256 amount) public {
    require(amount > 0, "Amount must be greater than 0");
    require(paymentAddressEnableMp[tokenAddress], "Payment address is not valid");
    payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress);
    userTopUpMp[msg.sender][tokenAddress] += amount;
    emit UserTopUp(msg.sender, feeCollectionWalletAddress, tokenAddress, amount);
}
```

The corresponding withdrawal routine `withdrawTopUpBalance()` accepts a `fromAddress` parameter and forwards it straight into `payWithERC20(tokenAddress, amount, fromAddress, msg.sender)` without ever checking that `fromAddress == msg.sender` or that the caller is the owner of the recorded balance. It also never decrements `userTopUpMp[fromAddress][tokenAddress]`, so the same credited balance can be re-withdrawn repeatedly. The `onlyOwner` modifier used throughout `Blueprint.sol` is absent here, and no `hasProject`/ownership guard is applied.

### Internal Pre-conditions

1. A victim has previously called `userTopUp(tokenAddress, amount)` and therefore holds a non-zero ERC20 allowance to the `BlueprintV5` contract (required for `safeTransferFrom` to succeed).
2. `paymentAddressEnableMp[tokenAddress] == true`, which is guaranteed for any token the victim was able to top up with.
3. `userTopUpMp[victim][tokenAddress] > 0`, so the accounting check inside `withdrawTopUpBalance()` passes.

### External Pre-conditions

1. The attacker only needs a normal EOA — no whitelist status, no NFT, no worker registration.
2. The victim's residual allowance to `BlueprintV5` is at least the top-up amount (the standard pattern after `userTopUp`, since the allowance is not reset).

### Attack Path

1. Victim calls `BlueprintCore.userTopUp(USDC, 1_000e6)`. This transfers 1,000 USDC to `feeCollectionWalletAddress` and sets `userTopUpMp[victim][USDC] = 1_000e6`. The victim's ERC20 allowance to `BlueprintV5` remains in place.
2. Attacker calls `withdrawTopUpBalance(USDC, 1_000e6, victim)` (or the overload that reads `fromAddress` from calldata).
3. `withdrawTopUpBalance()` reads `userTopUpMp[victim][USDC]`, confirms it is `>= amount`, and calls `payWithERC20(USDC, 1_000e6, victim, attacker)`.
4. `Payment::payWithERC20` executes `IERC20(USDC).safeTransferFrom(victim, attacker, 1_000e6)`, which succeeds because the victim's allowance is still live.
5. Attacker repeats step 2 until the victim's allowance or balance is exhausted, since `userTopUpMp` is never decremented.

### Impact

Any user who has ever topped up through `userTopUp()` can have their full ERC20 balance (and any other tokens for which they left an allowance to `BlueprintV5`) stolen by an unprivileged attacker. The protocol's top-up accounting becomes meaningless because the credited balance is never reduced, enabling repeated draining. This is a direct loss of user funds and warrants High severity.

### PoC

```solidity
// test/BlueprintV5.t.sol
contract WithdrawTopUpExploitTest is BlueprintTest {
    function test_anyoneCanDrainTopUp() public {
        address victim = address(0xBEEF);
        address attacker = address(0xCAFE);

        mockToken.mint(victim, 1_000e6);

        vm.startPrank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), 1_000e6);
        vm.stopPrank();

        assertEq(blueprint.userTopUpMp(victim, address(mockToken)), 1_000e6);

        // Attacker withdraws the victim's credited balance to themselves.
        vm.prank(attacker);
        blueprint.withdrawTopUpBalance(address(mockToken), 1_000e6, victim);

        assertEq(mockToken.balanceOf(attacker), 1_000e6);
        // Accounting is never decremented, so the drain can be repeated.
        assertEq(blueprint.userTopUpMp(victim, address(mockToken)), 1_000e6);
    }
}
```

### Mitigation

1. Remove the `fromAddress` parameter entirely and always derive the source from `msg.sender`:

```solidity
function withdrawTopUpBalance(address tokenAddress, uint256 amount) external {
    require(userTopUpMp[msg.sender][tokenAddress] >= amount, "insufficient top-up");
    userTopUpMp[msg.sender][tokenAddress] -= amount;
    payWithERC20(tokenAddress, amount, msg.sender, msg.sender);
}
```

2. Decrement `userTopUpMp` before any external call (checks-effects-interactions) to prevent re-entrancy and repeated withdrawals.
3. Consider routing withdrawals through the protocol's own treasury accounting rather than `safeTransferFrom` on the user's live allowance, and add a `nonReentrant` guard on both `userTopUp` and the withdrawal path.
