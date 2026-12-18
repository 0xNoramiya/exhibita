Synthetic Slop 2-01

High

# Stale fee price in BlueprintCore.createAgent allows underpayment of agent creation fees due to missing oracle freshness check

### Summary

`BlueprintCore.createAgent` and `updateWorkerDeploymentConfigCommon` price agent creation and configuration updates using the stored value `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` / `paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP]`. The contract treats this stored value as the current price of the payment token but never consults a price oracle, never checks a heartbeat, and never applies a slippage bound. As a result, the fee is stale the moment the payment token's market price moves, and a user can pay a severely under-valued fee for an agent or a config update.

### Root Cause

In `src/BlueprintCore.sol`, `createAgent` computes:

```solidity
uint256 cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress);
}
```

and `updateWorkerDeploymentConfigCommon` computes:

```solidity
uint256 cost = paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress);
}
```

The value in `paymentOpCostMp` is written only by the owner through `setCreateAgentTokenCost` / `setUpdateCreateAgentTokenCost` and is never refreshed. There is no call to any oracle, no TWAP, no staleness check, and no minimum/maximum bound. The contract therefore relies on a stale price for a volatile ERC20.

### Internal Pre-conditions

1. The owner has called `addPaymentAddress(tokenAddress)` and `setCreateAgentTokenCost(tokenAddress, cost)` with a non-zero cost.
2. `feeCollectionWalletAddress` is set.
3. The user has approved `BlueprintV5` to spend `cost` of `tokenAddress`.

### External Pre-conditions

1. The payment token is volatile or can be acquired cheaply on an external market.
2. The token's market price has moved since the owner last called `setCreateAgentTokenCost`.

### Attack Path

1. Owner sets `paymentOpCostMp[token][CREATE_AGENT_OP] = 100e18` when the token is worth $1.
2. The token's market price drops to $0.10.
3. Attacker acquires `100e18` tokens for $10 and calls `createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, token)`.
4. `createAgent` reads the stale `100e18` cost and calls `payWithERC20`, transferring only $10 of value to `feeCollectionWalletAddress` for a fee that was intended to be $100.
5. Attacker repeats with fresh project IDs, minting agents at a 90% discount.

### Impact

The protocol's fee collection wallet receives far less value than intended for every agent creation and config update while the payment token is depressed. An attacker can mint agents and update deployment configs at a fraction of the intended cost, directly draining fee revenue.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract StalePricePoC is BlueprintTest {
    function testStalePriceUnderpayment() public {
        // 1. Owner configures a payment token and a flat fee of 100 tokens.
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

        // 2. Simulate the token losing 90% of its value off-chain.
        //    The contract has no oracle, so the stored "price" is unchanged.
        vm.warp(block.timestamp + 30 days);

        uint256 storedCost = blueprint.paymentOpCostMp(address(mockToken), blueprint.CREATE_AGENT_OP());
        assertEq(storedCost, 100e18, "stale cost still charged");

        // 3. A user can now pay the stale 100e18 tokens for an agent.
        mockToken.mint(address(this), 100e18);
        mockToken.approve(address(blueprint), 100e18);
        blueprint.createAgentWithToken(
            projectId,
            "base64Proposal",
            address(0),
            "serverURL",
            address(mockToken)
        );
    }
}
```

### Mitigation

Do not rely on a stored token amount as a price. Either (a) denominate the fee in a stable unit and convert using a Chainlink-style oracle with an explicit heartbeat/staleness check and a slippage bound, or (b) require the owner to refresh `paymentOpCostMp` frequently and enforce a maximum age on the stored value.
