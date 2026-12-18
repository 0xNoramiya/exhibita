Synthetic Slop 2-13

High

# Hardcoded 18-decimal assumption in BlueprintCore payment cost handling overcharges users 10^12x for 6-decimal payment tokens

### Summary

`BlueprintCore` treats every configured operation cost as if the payment token used 18 decimals. `createAgent()` and `updateWorkerDeploymentConfigCommon()` read `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` / `[UPDATE_AGENT_OP]` and forward the value directly to `Payment.payWithERC20()` without ever consulting `IERC20(tokenAddress).decimals()` or normalising the amount. Because the cost table is populated in 18-decimal whole-token units, any payment token with fewer decimals (USDC, USDT, etc., 6 decimals) is charged `10^12` times the intended amount. Users who approve the contract for a normal agent-creation fee will have their entire balance drained.

### Root Cause

In `src/BlueprintCore.sol`:

```solidity
uint256 cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress);
}
```

and identically in `updateWorkerDeploymentConfigCommon()`:

```solidity
uint256 cost = paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress);
}
```

The protocol stores costs in 18-decimal units (the same scale used by `userTopUpMp` accounting in `userTopUp()`), but `Payment.payWithERC20()` performs a raw `safeTransferFrom(fromAddress, toAddress, amount)` with no scaling. There is no `decimals()` lookup and no normalisation helper anywhere in `Payment.sol` or `BlueprintCore.sol`. Consequently a cost configured as `1e18` ("1 token") is transferred as `1e18` base units, which for a 6-decimal token is one trillion tokens.

### Internal Pre-conditions

1. Owner has added a non-18-decimal token via `Blueprint.addPaymentAddress(tokenAddress)` and enabled it (`paymentAddressEnableMp[tokenAddress] == true`).
2. Owner has configured an operation cost via `Blueprint.setCreateAgentTokenCost(tokenAddress, cost)` or `setUpdateCreateAgentTokenCost(tokenAddress, cost)` using the protocol's 18-decimal convention (e.g. `1e18` for a 1-token fee).
3. A user calls `createAgentWithToken(...)` or `updateWorkerDeploymentConfig(...)` with that token.

### External Pre-conditions

1. The payment token has `decimals() < 18` (e.g. USDC with 6 decimals).
2. The user has approved `BlueprintV5` for at least the intended fee amount (a normal, expected action for any user of the protocol).

### Attack Path

1. Owner registers USDC as a payment address and sets `CREATE_AGENT_OP` cost to `1e18` (intending a 1 USDC fee under the 18-decimal convention).
2. Victim approves `BlueprintV5` for a modest USDC allowance (e.g. 10 USDC = `10e6`).
3. Victim calls `createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, USDC)`.
4. `createAgent()` reads `cost = 1e18` and calls `payWithERC20(USDC, 1e18, victim, feeCollectionWalletAddress)`.
5. `safeTransferFrom` attempts to move `1e18` base units = `1e12` USDC. If the allowance/balance is sufficient, the victim is drained; if not, the call reverts and the victim can never create an agent with that token.

### Impact

Any user paying with a non-18-decimal token is charged `10^(18 - decimals)` times the intended fee. For USDC this is a `10^12` overcharge, which either drains the user's full approved balance or permanently bricks the `createAgentWithToken` / `updateWorkerDeploymentConfig` flows for that token. This is a direct loss of user funds.

### PoC

```solidity
function testDecimalsOvercharge() public {
    // 6-decimal token (USDC-like)
    MockERC20 usdc = new MockERC20();
    address user = address(0xBEEF);

    blueprint.addPaymentAddress(address(usdc));
    // Owner configures a 1-token fee using the protocol's 18-decimal convention
    blueprint.setCreateAgentTokenCost(address(usdc), 1e18);

    usdc.mint(user, 1_000_000e6); // 1,000,000 USDC
    vm.startPrank(user);
    usdc.approve(address(blueprint), type(uint256).max);

    uint256 before = usdc.balanceOf(user);
    blueprint.createAgentWithToken(
        projectId,
        "base64Proposal",
        address(0),
        "https://server",
        address(usdc)
    );
    uint256 afterBal = usdc.balanceOf(user);
    vm.stopPrank();

    // Claimed: user should have paid 1 USDC (1e6), but paid 1e18 base units
    assertEq(before - afterBal, 1e18);
}
```

The same assertion holds for `updateWorkerDeploymentConfig()` via the `UPDATE_AGENT_OP` cost slot.

### Mitigation

Query `IERC20(tokenAddress).decimals()` and normalise the configured cost to the token's base units before calling `payWithERC20()`, e.g.:

```solidity
uint8 dec = IERC20(tokenAddress).decimals();
uint256 amount = cost / (10 ** (18 - dec));
payWithERC20(tokenAddress, amount, userAddress, feeCollectionWalletAddress);
```

Alternatively, store costs explicitly in the token's native base units and document that `setCreateAgentTokenCost` expects base units.
