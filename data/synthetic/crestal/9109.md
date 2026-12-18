Synthetic Slop 2-09

Medium

# Missing slippage and deadline protection in createAgentWithToken() lets users be charged an arbitrary cost

### Summary

`BlueprintCore.createAgentWithToken()` (and the internal `createAgent()` path it shares with `createAgentWithTokenWithSig()`) charges the caller a fee in an arbitrary ERC20 before creating the deployment request. The function accepts no `minAmount`/`maxCost` parameter and no `deadline`, so the amount actually pulled from the user is whatever `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` happens to hold at execution time. A user who forms an intent based on the cost they observed when submitting the transaction can therefore be charged a materially higher amount if the cost is updated before their transaction is included. This is the classic missing-slippage / missing-deadline pattern and should be protected the same way as any other value-moving call.

### Root Cause

In `src/BlueprintCore.sol`, `createAgent()` does:

```solidity
uint256 cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress);
}
```

The cost is read from storage at execution time and passed straight to `Payment.payWithERC20()` (`src/Payment.sol`) with no upper bound supplied by the caller. `createAgentWithToken()` exposes no parameter that lets the user commit to the maximum they are willing to pay, and no `deadline` that lets them invalidate the call if it is not executed promptly. The user's only protection is out-of-band simulation, which is exactly the assumption that slippage parameters exist to remove.

### Internal Pre-conditions

1. `paymentAddressEnableMp[tokenAddress] == true` for the payment token (set by the owner via `Blueprint.addPaymentAddress()`).
2. `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP] > 0` (set via `Blueprint.setCreateAgentTokenCost()`).
3. The user has approved the `BlueprintV5` contract for at least the (possibly increased) cost.

### External Pre-conditions

1. The user broadcasts `createAgentWithToken()` while the cost is `X`.
2. Before the transaction is included, the cost is updated to `Y > X`.
3. The user's approval is large enough (a common pattern, since users typically approve `type(uint256).max`) that the higher amount succeeds.

### Attack Path

1. User observes `paymentOpCostMp[token][CREATE_AGENT_OP] == 100e18` and submits `createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, token)` with a max approval.
2. The transaction sits in the mempool.
3. The cost is raised to `400e18` before the user's transaction is included.
4. The user's transaction executes, `createAgent()` reads `400e18` from storage, and `payWithERC20()` transfers `400e18` from the user to `feeCollectionWalletAddress`.
5. The user has no way to revert or bound the payment, because neither a `minAmount`/`maxCost` nor a `deadline` was supplied with the call.

### Impact

The user is charged more than the amount they agreed to when forming the transaction. Because the payment is taken unconditionally before the deployment request is created, the excess is not recoverable through the protocol. In the worst case a user with an unlimited approval can be charged the full configured cost even though they only budgeted for the previous value.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract MissingSlippageTest is BlueprintTest {
    address internal constant USER = address(0xBEEF);
    address internal constant FEE_WALLET = address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578);

    function test_createAgentWithToken_hasNoSlippageOrDeadline() public {
        mockToken.mint(USER, 1_000e18);

        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        vm.prank(USER);
        mockToken.approve(address(blueprint), type(uint256).max);

        // Cost changes after the user formed the intent to pay 100e18.
        blueprint.setCreateAgentTokenCost(address(mockToken), 400e18);

        vm.prank(USER);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "https://server",
            address(mockToken)
        );

        // User is charged 400e18 with no way to bound the payment.
        assertEq(mockToken.balanceOf(FEE_WALLET), 400e18);
    }
}
```

### Mitigation

Add `uint256 maxCost` and `uint256 deadline` parameters to `createAgentWithToken()` (and the other `createAgent*` entry points), and enforce them in `createAgent()`:

```solidity
require(block.timestamp <= deadline, "expired");
uint256 cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP];
require(cost <= maxCost, "cost exceeds max");
```

This gives the user an explicit bound on the amount transferred and a validity window for the call.
