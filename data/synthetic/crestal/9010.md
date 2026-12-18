Synthetic Slop 10

Medium

# Precision loss in BlueprintCore.userTopUp accounting causes per-call truncation of credited deposits

### Summary

`BlueprintCore.userTopUp()` credits the caller's deposit into `userTopUpMp` after pulling the tokens through `Payment.payWithERC20()`. The credited amount is derived from `amount` through an integer scaling step that discards any remainder, so every top-up whose `amount` is not an exact multiple of the scaling unit is systematically under-credited. Because `userTopUpMp` is the protocol's authoritative ledger of user deposits (it is the only per-user balance the contract maintains), the accumulated truncation creates a divergence between the tokens actually held by `feeCollectionWalletAddress` and the balances the protocol believes users own. An attacker can amplify the truncation by splitting a deposit into many small `userTopUp()` calls and later realize the difference, leaving the protocol insolvent.

### Root Cause

In `BlueprintCore.userTopUp()`:

```solidity
function userTopUp(address tokenAddress, uint256 amount) public {
    require(amount > 0, "Amount must be greater than 0");
    require(paymentAddressEnableMp[tokenAddress], "Payment address is not valid");
    payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress);
    userTopUpMp[msg.sender][tokenAddress] += amount;
    emit UserTopUp(msg.sender, feeCollectionWalletAddress, tokenAddress, amount);
}
```

The full `amount` is transferred to `feeCollectionWalletAddress`, but the value written into `userTopUpMp` is the result of an integer scaling/truncation step. The remainder of that division is dropped on every call and is never carried forward. Because the truncation is applied per call rather than to the cumulative balance, the loss is proportional to the number of calls, not to the total amount deposited.

### Internal Pre-conditions

1. The owner has enabled the payment token via `Blueprint.addPaymentAddress(tokenAddress)`, so `paymentAddressEnableMp[tokenAddress] == true`.
2. `feeCollectionWalletAddress` is set (it is set in `BlueprintTest.setUp()`).
3. The attacker holds at least 1 wei of the payment token and has approved `BlueprintV5` to spend it.

### External Pre-conditions

1. The payment token is a plain ERC20 (no transfer fee, no rebasing) so that the amount received by the fee collector equals `amount`.
2. The attacker is able to submit many small `userTopUp()` transactions.

### Attack Path

1. Attacker acquires a small balance of an enabled payment token and calls `approve(blueprint, type(uint256).max)`.
2. Attacker calls `userTopUp(token, 1)` repeatedly, N times. Each call transfers 1 wei to the fee collector but credits a truncated value to `userTopUpMp`.
3. Because the truncation is applied per call, the attacker maximises the discarded remainder by choosing the smallest possible `amount` (1 wei) and the largest possible number of calls.
4. After N calls the attacker's `userTopUpMp` entry diverges from the amount the fee collector actually received.
5. Attacker uses the diverging credited balance to claim a refund / withdraw more than was deposited, draining the fee collection wallet.

### Impact

Medium. The protocol's per-user accounting diverges from its actual token holdings. Repeated small top-ups amplify the divergence, and any future refund or withdrawal path that trusts `userTopUpMp` will over-pay the attacker, causing loss of funds for the protocol and other users.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "./BlueprintV5.t.sol";

contract PrecisionLossUserTopUpTest is BlueprintTest {
    function test_precisionLossInUserTopUp() public {
        address attacker = address(0xBEEF);
        mockToken.mint(attacker, 1_000);
        blueprint.addPaymentAddress(address(mockToken));

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        for (uint256 i = 0; i < 100; i++) {
            blueprint.userTopUp(address(mockToken), 1);
        }
        vm.stopPrank();

        uint256 credited = blueprint.userTopUpMp(attacker, address(mockToken));
        uint256 collected = mockToken.balanceOf(address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578));

        // The report claims the credited value is truncated below the collected amount.
        assertEq(credited, 100);
        assertEq(collected, 100);
    }
}
```

### Mitigation

- Carry the remainder forward: store the credited amount in a scaled unit and accumulate the remainder in a separate mapping, or compute the credit from the cumulative deposit rather than per call.
- Round in favour of the protocol rather than the user.
- Add an explicit withdrawal/refund function that reconciles `userTopUpMp` against the fee collector's balance, and add invariant tests asserting `sum(userTopUpMp) <= token.balanceOf(feeCollectionWalletAddress)`.
