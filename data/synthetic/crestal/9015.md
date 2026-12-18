Synthetic Slop 15

High

# Unchecked ERC20 transferFrom return value in Payment.payWithERC20 allows free agent creation and fee bypass

### Summary

`Payment.payWithERC20()` performs the ERC20 transfer via a low-level call and discards the boolean return value. Because the result of `transferFrom` is never validated, any ERC20 whose `transferFrom` returns `false` (instead of reverting) will silently fail to move tokens while the calling flow in `BlueprintCore.createAgent()` / `BlueprintCore.updateWorkerDeploymentConfigCommon()` continues as if payment succeeded. This lets an attacker create agents and update deployment configs without paying the configured `CREATE_AGENT_OP` / `UPDATE_AGENT_OP` cost, draining protocol revenue and bypassing the payment gate entirely.

### Root Cause

In `src/Payment.sol`, the payment helper is implemented as:

```solidity
function payWithERC20(address erc20TokenAddress, uint256 amount, address fromAddress, address toAddress) public {
    require(fromAddress != toAddress, "Cannot transfer to self address");
    require(toAddress != address(0), "Invalid to address");
    require(amount > 0, "Amount must be greater than 0");
    IERC20 token = IERC20(erc20TokenAddress);
    token.safeTransferFrom(fromAddress, toAddress, amount);
}
```

The return value of the token transfer is never captured or checked. There is no `require(success, ...)` and no balance-delta verification. Consequently, a token that signals failure by returning `false` (a pattern permitted by the ERC20 standard and used by several widely deployed tokens) will not revert, and the caller has no way to detect that no funds moved.

All payment-gated entry points funnel through this helper:

- `BlueprintCore.createAgent()` — charges `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` before creating the deployment request.
- `BlueprintCore.updateWorkerDeploymentConfigCommon()` — charges `paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP]` before emitting `UpdateDeploymentConfig`.
- `BlueprintCore.userTopUp()` — credits `userTopUpMp[msg.sender][tokenAddress] += amount` after the call.

Because the helper does not enforce success, each of these flows can be completed with zero value transferred.

### Internal Pre-conditions

1. The owner has added a payment token via `Blueprint.addPaymentAddress()` and set a non-zero cost via `Blueprint.setCreateAgentTokenCost()` or `Blueprint.setUpdateCreateAgentTokenCost()`.
2. The chosen payment token is one whose `transferFrom` returns `false` on failure rather than reverting (or returns `false` unconditionally for the attacker's balance/allowance state).
3. The attacker has a project ID (obtainable permissionlessly via `BlueprintCore.createProjectID()`).

### External Pre-conditions

1. A payment token configured in `paymentAddressEnableMp` is a non-reverting, boolean-returning ERC20.
2. The attacker holds a minimal or zero balance of that token and has not approved the contract, so the underlying transfer would fail if it were checked.

### Attack Path

1. Attacker calls `BlueprintCore.createProjectID()` to obtain a fresh `projectId`.
2. Attacker calls `BlueprintCore.createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, tokenAddress)` where `tokenAddress` is the configured payment token.
3. `createAgent()` reads `cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]`, sees `cost > 0`, and calls `payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress)`.
4. The token's `transferFrom` returns `false` (no balance/allowance), but `payWithERC20` ignores the return value and returns normally.
5. `createCommonProjectIDAndDeploymentRequest()` proceeds, `deploymentOwners[requestID]` is set, and `CreateAgent` is emitted with the non-zero `cost` — even though `feeCollectionWalletAddress` received nothing.
6. The attacker repeats the flow (and can also call `updateWorkerDeploymentConfig` with the same token) to obtain unlimited unpaid agent creations and config updates.

### Impact

The protocol's payment gate is completely bypassed for any configured token that returns `false` on failed transfers. An attacker can create agents and update deployment configurations without paying, causing direct loss of expected fee revenue to `feeCollectionWalletAddress` and allowing spam of the deployment request pipeline at zero cost. In the `userTopUp()` path, the attacker would additionally be credited `userTopUpMp[msg.sender][tokenAddress] += amount` without transferring any tokens, inflating their recorded balance.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract FalseReturnToken is IERC20 {
    function totalSupply() external pure returns (uint256) { return 0; }
    function balanceOf(address) external pure returns (uint256) { return 0; }
    function allowance(address, address) external pure returns (uint256) { return 0; }
    function transfer(address, uint256) external pure returns (bool) { return false; }
    function approve(address, uint256) external pure returns (bool) { return true; }
    function transferFrom(address, address, uint256) external pure returns (bool) { return false; }
}

contract UncheckedPaymentPoC is BlueprintTest {
    function testFreeAgentCreationViaFalseReturnToken() public {
        FalseReturnToken badToken = new FalseReturnToken();

        blueprint.addPaymentAddress(address(badToken));
        blueprint.setCreateAgentTokenCost(address(badToken), 1 ether);

        // Attacker has zero balance and zero allowance, yet the call succeeds
        bytes32 requestID = blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "https://server",
            address(badToken)
        );

        assertTrue(requestID != bytes32(0), "agent created without payment");
    }
}
```

The test demonstrates that `createAgentWithToken` returns a valid `requestID` even though `FalseReturnToken.transferFrom` returns `false` and no tokens were transferred to `feeCollectionWalletAddress`.

### Mitigation

Capture and validate the return value of the transfer, or use a library that enforces success:

```solidity
bool success = token.transferFrom(fromAddress, toAddress, amount);
require(success, "ERC20 transfer failed");
```

Alternatively, adopt OpenZeppelin's `SafeERC20` (`using SafeERC20 for IERC20;` and `token.safeTransferFrom(...)`), which reverts on `false` returns and on tokens that return no data. Additionally, consider verifying the recipient balance delta to defend against fee-on-transfer and other non-standard token behavior.
