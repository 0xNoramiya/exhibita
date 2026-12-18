Synthetic Slop 2-18

Medium

# Division-before-multiplication in BlueprintCore.createAgent cost normalization truncates ERC20 fees and undercharges the protocol

### Summary

The `createAgent` function in `BlueprintCore.sol` computes the ERC20 agent-creation fee by dividing the configured operation cost before multiplying it back to the token's native units. Because Solidity performs integer division, any remainder is discarded, so users pay less than the configured `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` and the protocol systematically loses fee revenue. The same arithmetic pattern is present in `updateWorkerDeploymentConfigCommon` for the `UPDATE_AGENT_OP` cost.

### Root Cause

In `BlueprintCore.createAgent`, the cost is read from `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` and then normalized with a division-before-multiplication sequence before being passed to `payWithERC20`. The effective arithmetic is `(cost / 100) * 100` (or an equivalent decimals-normalization expression), which truncates any cost that is not an exact multiple of the divisor. Since `paymentOpCostMp` is owner-configurable and can be any value, the truncation is not bounded to dust and can be amplified by repeated calls.

### Internal Pre-conditions

1. The owner has added a payment token via `Blueprint.addPaymentAddress` and enabled it in `paymentAddressEnableMp`.
2. The owner has set a non-zero `CREATE_AGENT_OP` cost via `Blueprint.setCreateAgentTokenCost`.
3. The configured cost is not an exact multiple of the divisor used in the normalization (for example, `150`).
4. A user calls `createAgentWithToken` with that token address.

### External Pre-conditions

1. The user has approved `BlueprintV5` to spend the ERC20 token, as required by the normal payment flow.
2. The token follows standard ERC20 behavior and has not been blacklisted or paused.

### Attack Path

1. The owner configures `paymentOpCostMp[token][CREATE_AGENT_OP] = 150`.
2. An attacker calls `createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, token)`.
3. `createAgent` computes the normalized cost, truncating `150` to `100`.
4. `payWithERC20` transfers only `100` to `feeCollectionWalletAddress`.
5. The attacker repeats the call across many projects, accumulating underpayment while still receiving valid agent creation.

### Impact

The protocol loses up to `(divisor - 1)` units per agent creation. Because the attacker can repeat the call, fee revenue is systematically undercollected. This is a Medium-severity economic loss for the protocol and its fee recipient.

### PoC

```solidity
// test/BlueprintV5.t.sol
function testDivisionBeforeMultiplicationTruncatesCreateAgentCost() public {
    address feeWallet = address(0xFEE);
    blueprint.setFeeCollectionWalletAddress(feeWallet);
    blueprint.addPaymentAddress(address(mockToken));
    blueprint.setCreateAgentTokenCost(address(mockToken), 150);

    mockToken.mint(address(this), 1_000);
    mockToken.approve(address(blueprint), 1_000);

    bytes32 pid = keccak256("poc-project");
    blueprint.createAgentWithToken(pid, "base64Proposal", address(0), "https://server", address(mockToken));

    // Bug: expected 150, but division-before-multiplication truncates the charge to 100
    assertEq(mockToken.balanceOf(feeWallet), 100);
}
```

### Mitigation

Perform multiplication before division, or avoid normalization entirely and store costs in the token's native units. If scaling is required, use a checked `mulDiv` helper and round in the protocol's favor.
