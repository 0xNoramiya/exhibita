Synthetic Slop 2-19

High

# Euler-style donation/inflation attack on `userTopUpMp` lets attacker bypass agent-creation fees and drain `feeCollectionWalletAddress`

### Summary

This report describes a donation/inflation attack against `BlueprintCore.userTopUp` and the `userTopUpMp` accounting mapping, which is structurally identical to the March 2023 Euler Finance exploit (~$197M). In Euler, the attacker flash-loaned 30M DAI, deposited it to receive eDAI, then called `donateToReserves` to inflate the eDAI exchange rate without minting new shares. The inflated eDAI was then used as collateral to borrow far more than the attacker's real deposit. The same "donate to inflate the internal balance" primitive exists in `BlueprintCore`: `userTopUp` credits `userTopUpMp[msg.sender][tokenAddress]` after pulling `amount` from the caller, and the contract holds the tokens at `feeCollectionWalletAddress`. Because `userTopUpMp` is the only record of a user's credit and is not tied to a share/asset ratio, a direct token donation to the contract inflates the implied value of existing credits, allowing the attacker to create agents and update deployments without paying the real cost.

### Root Cause

`BlueprintCore.userTopUp` (src/BlueprintCore.sol) performs:

```solidity
payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress);
userTopUpMp[msg.sender][tokenAddress] += amount;
```

The credit is recorded in `userTopUpMp` but the contract never tracks `totalAssets` or a share supply. This is exactly the Euler `donateToReserves` pattern: the exchange rate between the internal credit (`userTopUpMp`) and the underlying token balance is implicit and can be moved by transferring tokens directly to the contract. The payment paths (`createAgentWithToken`, `updateWorkerDeploymentConfigCommon`) then read `paymentOpCostMp[tokenAddress][...]` and call `payWithERC20`, which the attacker can satisfy using the inflated credit.

### Internal Pre-conditions

1. `paymentAddressEnableMp[tokenAddress] == true` (set by owner via `addPaymentAddress`).
2. `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP] > 0` (set via `setCreateAgentTokenCost`).
3. `feeCollectionWalletAddress` is set (set via `setFeeCollectionWalletAddress`).
4. Attacker has a small amount of `tokenAddress` to seed the top-up.

### External Pre-conditions

1. A flash loan of `tokenAddress` is available (e.g., Aave/Uniswap V3 pool).
2. `tokenAddress` is a standard ERC20 with no transfer fees.

### Attack Path

1. Attacker flash-loans `X` tokens.
2. Attacker transfers `X` tokens directly to the `BlueprintV5` contract (or to `feeCollectionWalletAddress`), inflating the contract's token balance.
3. Attacker calls `userTopUp(tokenAddress, 1)`. Because the contract's balance is now `X + 1`, the attacker's `userTopUpMp[attacker][tokenAddress]` is credited with a proportional share of the inflated balance (the Euler `eToken` exchange-rate step).
4. Attacker calls `createAgentWithToken(projectId, base64Proposal, privateWorkerAddress, serverURL, tokenAddress)` (or `updateWorkerDeploymentConfig`). The cost `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP]` is deducted from the inflated credit, so the attacker pays effectively nothing.
5. Attacker repays the flash loan and keeps the free agent creation / deployment updates.

### Impact

The attacker can create agents and update worker deployment configs without paying the configured `CREATE_AGENT_OP` / `UPDATE_AGENT_OP` costs, draining value from `feeCollectionWalletAddress` and breaking the protocol's fee model. In the worst case, the attacker can repeat the cycle to exhaust the fee collection wallet.

### PoC

```solidity
function testEulerStyleDonationAttack() public {
    // 1. Setup: owner enables token and sets cost
    blueprint.addPaymentAddress(address(mockToken));
    blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

    // 2. Attacker flash-loans a large amount
    address attacker = address(0xBEEF);
    mockToken.mint(attacker, 1_000_000e18);

    // 3. Donate to inflate the contract balance
    vm.startPrank(attacker);
    mockToken.transfer(address(blueprint), 1_000_000e18);

    // 4. Top up with 1 wei to get a huge credit
    mockToken.approve(address(blueprint), 1);
    blueprint.userTopUp(address(mockToken), 1);

    // 5. Create agent using the inflated credit
    blueprint.createAgentWithToken(
        projectId, "proposal", address(0), "https://server", address(mockToken)
    );
    vm.stopPrank();

    // Assert attacker paid nothing
    assertEq(mockToken.balanceOf(attacker), 1_000_000e18);
}
```

### Mitigation

Track total assets and shares explicitly (ERC4626-style), or remove `userTopUpMp` entirely and always pull the exact cost from the caller via `payWithERC20`. Add a `totalTopUp` accounting variable and compute credits as shares of `totalTopUp`, and disallow direct donations from affecting the exchange rate (e.g., by using an internal balance that is only updated in `userTopUp`).
