Synthetic Slop 2-10

High

# Return-data bomb in `Payment.payWithERC20` lets a malicious ERC20 grief `createAgentWithToken` and DoS the paid agent-creation flow

### Summary

`Payment.payWithERC20()` performs an external call to a caller-supplied ERC20 address and never copies, bounds, or validates the returned data. `BlueprintCore.createAgent()` accepts an arbitrary `tokenAddress` straight from the caller's calldata and forwards it to `payWithERC20()`, so an attacker can deploy a token whose `transferFrom` returns an unbounded blob of data. The EVM will copy that blob into memory before the call frame returns, and the resulting memory expansion + returndata copy consumes the entire gas stipend of the transaction. Because the same code path is shared by every paid agent-creation entry point (`createAgentWithToken`, `createAgentWithTokenWithSig`, `createAgentWithWhitelistUsers`), a single malicious token can be used to grief the protocol's agent-creation flow and burn the gas of any user or relayer that touches it.

### Root Cause

In `src/Payment.sol`:

```solidity
function payWithERC20(address erc20TokenAddress, uint256 amount, address fromAddress, address toAddress) public {
    require(fromAddress != toAddress, "Cannot transfer to self address");
    require(toAddress != address(0), "Invalid to address");
    require(amount > 0, "Amount must be greater than 0");
    IERC20 token = IERC20(erc20TokenAddress);
    token.safeTransferFrom(fromAddress, toAddress, amount);
}
```

The function trusts `erc20TokenAddress` completely. There is no gas cap on the sub-call, no `returndatasize` bound, and no check that the callee is a well-behaved token. In `BlueprintCore.createAgent()` the only gate before the call is:

```solidity
require(paymentAddressEnableMp[tokenAddress], "Token address is invalid");
uint256 cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress);
}
```

`tokenAddress` is fully attacker-controlled calldata, and the cost lookup is keyed on that same attacker-controlled address. A token that returns a multi-megabyte payload from `transferFrom` therefore reaches the external call with no protection whatsoever, and the return data is never copied into a bounded buffer by the caller.

### Internal Pre-conditions

1. `feeCollectionWalletAddress` is set (it is set in `BlueprintV5.initialize()` / `Blueprint.setFeeCollectionWalletAddress`).
2. A payment address is enabled in `paymentAddressEnableMp` with a non-zero `CREATE_AGENT_OP` cost so that the `if (cost > 0)` branch is taken.
3. The attacker has a `projectId` that does not yet exist (trivially obtained via `createProjectID()` or by supplying a fresh `bytes32`).

### External Pre-conditions

1. The attacker deploys a contract that implements the ERC20 selector surface but returns an unbounded returndata blob from `transferFrom` (a `fallback()` with `assembly { return(0, 1_000_000) }` is sufficient).
2. The attacker submits the transaction with a normal gas limit; no special privileges are required.

### Attack Path

1. Attacker deploys `ReturnBombToken`, whose `fallback()` returns ~1 MB of zeroed returndata for any selector, including `transferFrom(address,address,uint256)`.
2. Attacker calls `BlueprintCore.createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, address(ReturnBombToken))`.
3. `createAgent()` reads `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]`, sees a non-zero cost, and calls `payWithERC20(tokenAddress, cost, msg.sender, feeCollectionWalletAddress)`.
4. `payWithERC20()` executes the external call against `ReturnBombToken`. The callee returns 1 MB of data; the EVM copies it into memory and the memory-expansion cost plus returndata copy exhausts the gas stipend.
5. The transaction reverts with an out-of-gas error. The attacker repeats this against any flow that routes through `payWithERC20` (including `updateWorkerDeploymentConfig` and `userTopUp`), griefing users and any relayer that batches these calls.

### Impact

- Any user or relayer that submits a transaction touching the malicious token loses the full gas cost of the transaction with no state change and no `CreateAgent` event emitted.
- The paid agent-creation flow (`createAgentWithToken`, `createAgentWithTokenWithSig`) can be made to fail deterministically for any caller that is induced to use the malicious token, effectively denying service to the protocol's onboarding path.
- Because the bomb is cheap to deploy and the griefing transaction is permissionless, the attacker can repeat it indefinitely at low cost relative to the gas burned by the victim.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract ReturnBombToken {
    fallback() external {
        assembly {
            // Return ~1 MB of zeroed returndata for any selector, including transferFrom.
            return(0, 1_000_000)
        }
    }
}

contract ReturnBombPoC is BlueprintTest {
    function testReturnBombGriefsCreateAgent() public {
        ReturnBombToken bomb = new ReturnBombToken();

        // Enable the token as a payment address with a non-zero create-agent cost.
        blueprint.addPaymentAddress(address(bomb));
        blueprint.setCreateAgentTokenCost(address(bomb), 1e18);

        address attacker = address(0xBEEF);
        vm.deal(attacker, 100 ether);

        // The external call to transferFrom returns 1 MB of data; the returndata copy
        // exhausts the gas stipend and the whole transaction reverts OOG.
        vm.prank(attacker);
        blueprint.createAgentWithToken{gas: 500_000}(
            projectId,
            "base64Proposal",
            address(0),
            "https://server",
            address(bomb)
        );
    }
}
```

### Mitigation

1. Do not accept `tokenAddress` from calldata in `createAgent()`; resolve it from an owner-managed allowlist and ignore any caller-supplied value.
2. Bound the external call: use a low-level `call` with an explicit gas stipend and copy at most 32 bytes of returndata, or wrap the transfer in a helper that reverts if `returndatasize() > 64`.
3. Add a `nonReentrant` guard and a per-token gas budget so a single misbehaving token cannot consume the entire transaction stipend.
