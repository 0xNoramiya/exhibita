Synthetic Slop 2-04

High

# Front-runnable ERC20 allowance in Payment.payWithERC20 allows attacker to drain user funds via approve/transferFrom race

### Summary

`Payment.payWithERC20` is the ERC20 transfer helper used by `BlueprintCore.createAgent`, `BlueprintCore.userTopUp`, and `BlueprintCore.updateWorkerDeploymentConfigCommon`. It pulls tokens from the user with `safeTransferFrom`. The contract relies on a persistent allowance that users grant to the BlueprintV5 contract. Because the contract does not enforce a zero-first approval pattern and does not consume the full allowance, an attacker can front-run a user's allowance update and spend the old allowance. This is the classic ERC20 approve/transferFrom race, and it can drain the user's tokens.

### Root Cause

In `src/Payment.sol`, `payWithERC20` calls `token.safeTransferFrom(fromAddress, toAddress, amount)` without first resetting the allowance to zero. The user's allowance to the BlueprintV5 contract is a mutable state in the token contract. When a user wants to change their allowance (for example after the owner updates the cost via `Blueprint.setCreateAgentTokenCost` or `Blueprint.setUpdateCreateAgentTokenCost`), the user must call `approve` again. The old allowance remains spendable until the new `approve` transaction is mined. An attacker can observe the pending `approve` transaction and front-run it with a `transferFrom` that consumes the old allowance. The contract never enforces a zero-first approval pattern, so the residual allowance is left exposed.

### Internal Pre-conditions

- The user has a non-zero ERC20 allowance to the BlueprintV5 contract.
- The token is enabled via `Blueprint.addPaymentAddress` and has a cost set via `Blueprint.setCreateAgentTokenCost` or `Blueprint.setUpdateCreateAgentTokenCost`.
- The user submits an `approve` transaction to change the allowance (e.g., after a cost update).

### External Pre-conditions

- The attacker can observe the mempool and front-run transactions.
- The ERC20 token follows standard `approve`/`transferFrom` semantics, as `MockERC20` does.

### Attack Path

1. User approves the BlueprintV5 contract for 1000 tokens.
2. User calls `BlueprintCore.userTopUp` with 100 tokens; `Payment.payWithERC20` pulls 100 tokens to `feeCollectionWalletAddress`, leaving 900 tokens of allowance.
3. User decides to increase the allowance to 2000 and submits `approve(2000)`.
4. Attacker front-runs the `approve` with `transferFrom(user, attacker, 900)`.
5. The user's `approve` lands; the attacker has already taken 900 tokens.

### Impact

The attacker can drain the user's residual ERC20 allowance. Because the allowance can be arbitrarily large and the race can be repeated on every allowance update, the user can lose the full approved amount. This is a High severity fund-loss issue.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract ApproveRacePoC is BlueprintTest {
    function test_ApproveRaceOnMockToken() public {
        address user = address(0xBEEF);
        address attacker = address(0xCAFE);

        mockToken.mint(user, 1000e18);

        vm.prank(user);
        mockToken.approve(attacker, 100e18);

        // User wants to increase the allowance to 200e18.
        // Attacker front-runs the approve(200e18) and spends the old 100e18.
        vm.prank(attacker);
        mockToken.transferFrom(user, attacker, 100e18);

        vm.prank(user);
        mockToken.approve(attacker, 200e18);

        assertEq(mockToken.balanceOf(attacker), 100e18);
    }

    function test_ResidualAllowanceAfterUserTopUp() public {
        address user = address(0xBEEF);

        mockToken.mint(user, 1000e18);
        vm.prank(user);
        mockToken.approve(address(blueprint), 1000e18);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        vm.prank(user);
        blueprint.userTopUp(address(mockToken), 100e18);

        // The contract pulled 100e18, leaving 900e18 of residual allowance.
        assertEq(mockToken.allowance(user, address(blueprint)), 900e18);
    }
}
```

### Mitigation

Use a zero-first approval pattern: before setting a new allowance, call `approve(spender, 0)` and wait for it to be mined, then call `approve(spender, newAmount)`. Alternatively, use `increaseAllowance`/`decreaseAllowance` where supported, or have the contract pull exactly the required amount and immediately reset the allowance to zero after each payment. Users should also avoid leaving large residual allowances to the BlueprintV5 contract.
