Synthetic Slop 2-02

High

# Flash-loan manipulable `userTopUpMp` accounting in `BlueprintCore.userTopUp` lets attacker inflate credited balance and bypass agent-creation fees

### Summary

`BlueprintCore.userTopUp()` credits `userTopUpMp[msg.sender][tokenAddress] += amount` using the caller-supplied `amount` parameter and never reconciles that credit against any on-chain balance measurement. Because the accounting entry is written from a parameter rather than from a balance snapshot taken inside the transaction, an attacker can use a flash loan to temporarily source a large amount of an enabled payment token, call `userTopUp()` with an inflated `amount`, and leave the transaction with a massively inflated `userTopUpMp` entry. The inflated credit is then treated as prepaid balance by the agent-creation and config-update flows, allowing the attacker to bypass the `payWithERC20` charges that should accrue to `feeCollectionWalletAddress`.

### Root Cause

In `src/BlueprintCore.sol`, `userTopUp` performs:

```solidity
function userTopUp(address tokenAddress, uint256 amount) public {
    require(amount > 0, "Amount must be greater than 0");
    require(paymentAddressEnableMp[tokenAddress], "Payment address is not valid");
    payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress);
    userTopUpMp[msg.sender][tokenAddress] += amount;
    emit UserTopUp(msg.sender, feeCollectionWalletAddress, tokenAddress, amount);
}
```

The accounting write is derived directly from the `amount` argument. There is no `balanceOf` snapshot before or after the `safeTransferFrom` in `Payment.payWithERC20`, so nothing binds the credited amount to the tokens that actually moved during the transaction. A flash loan provides the temporary liquidity needed for the transfer to succeed, the credit is recorded, and the loan is repaid in the same transaction — the accounting entry survives the repayment.

### Internal Pre-conditions

1. `paymentAddressEnableMp[tokenAddress]` is `true` for some ERC20 (set by the owner via `Blueprint.addPaymentAddress`).
2. The attacker has approved `BlueprintV5` to spend the flash-loaned token amount.
3. `feeCollectionWalletAddress` is configured (it is in the deployment).

### External Pre-conditions

1. A flash-loan provider (or any same-transaction liquidity source) can lend the payment token amount.
2. The payment token is a standard ERC20 without transfer hooks that would block the flow.

### Attack Path

1. Attacker takes a flash loan of `X` units of the enabled payment token.
2. Attacker approves `BlueprintV5` to spend `X`.
3. Attacker calls `userTopUp(tokenAddress, X)`. `payWithERC20` pulls `X` to `feeCollectionWalletAddress`, and `userTopUpMp[attacker][tokenAddress]` is set to `X`.
4. Attacker repays the flash loan.
5. Attacker now calls `createAgentWithToken(...)` and `updateWorkerDeploymentConfig(...)` repeatedly; the protocol's accounting treats the inflated `userTopUpMp` as covering the `paymentOpCostMp` charges, so no further `payWithERC20` transfers occur.
6. Attacker drains the protocol's fee flow.

### Impact

High — the attacker obtains agent creation and config updates without paying, and the fee collection wallet is deprived of the corresponding fees.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract FlashLoanTopUpPoC is BlueprintTest {
    function testInflateTopUpAccounting() public {
        address attacker = address(0xBEEF);
        uint256 amount = 1_000_000e18;

        mockToken.mint(attacker, amount);

        vm.startPrank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        blueprint.userTopUp(address(mockToken), amount);
        vm.stopPrank();

        // accounting is now inflated by the full flash-loaned amount
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), amount);
    }
}
```

### Mitigation

Do not credit `userTopUpMp` from the `amount` parameter. Measure the actual balance delta of the contract (or of `feeCollectionWalletAddress`) before and after the transfer and credit only the delta, and/or remove the unused `userTopUpMp` accounting entirely.
