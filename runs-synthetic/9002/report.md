Synthetic Slop 02

High

# Unrestricted `setCreateAgentTokenCost()` allows anyone to zero out agent creation fees and drain protocol revenue

### Summary

The `setCreateAgentTokenCost()` function in `src/Blueprint.sol` allows any arbitrary caller to modify the cost of agent creation for any registered payment token. An attacker can call it with `cost = 0`, after which every subsequent `createAgentWithToken()` call bypasses payment entirely (see `BlueprintCore.createAgent()`, where `if (cost > 0)` gates the `payWithERC20` transfer). This lets an attacker and any coordinated group create unlimited agents for free, directly starving the protocol's fee-collection wallet of all revenue.

### Root Cause

In `src/Blueprint.sol`, `setCreateAgentTokenCost()` writes directly to the privileged `paymentOpCostMp` mapping without verifying that `msg.sender` is the contract owner:

```solidity
function setCreateAgentTokenCost(address paymentAddress, uint256 cost) public onlyOwner {
    ...
    paymentOpCostMp[paymentAddress][CREATE_AGENT_OP] = cost;
    ...
}
```

The function is declared `public` with no access restriction on the caller, so the cost for the `CREATE_AGENT_OP` operation can be set to zero by anyone. Once `paymentOpCostMp[token][CREATE_AGENT_OP] == 0`, the check in `createAgent()` — `if (cost > 0) { payWithERC20(...) }` — silently skips the transfer, and the agent is created at no charge.

### Internal Pre-conditions

1. The owner has registered at least one payment token via `addPaymentAddress()`.
2. The owner has set a non-zero creation cost via `setCreateAgentTokenCost()` (normal protocol operation).
3. The attacker needs nothing — no whitelist status, no NFT, no token balance.

### External Pre-conditions

None. The attack works on any chain where the `BlueprintV5` proxy is deployed and requires no external protocol interaction.

### Attack Path

1. Attacker observes on-chain that `paymentOpCostMp[USDC][CREATE_AGENT_OP] == 100e6` (or whatever the owner configured).
2. Attacker calls `setCreateAgentTokenCost(USDC, 0)` directly. Because there is no owner check on the caller, the transaction succeeds and emits `CreateAgentTokenCost(USDC, 0)`.
3. Attacker calls `createAgentWithToken(projectId, base64Proposal, workerAddress, serverURL, USDC)` repeatedly. Each call now takes the `cost == 0` branch inside `createAgent()`, so `payWithERC20` is never invoked and no tokens reach `feeCollectionWalletAddress`.
4. Attacker (and anyone else who front-runs or copy-pastes the attack) mints unlimited free agents, while the fee wallet receives zero revenue. The attacker can also grief by setting the cost to an absurd value for other tokens, or repeatedly toggling costs to disrupt accounting.

### Impact

Complete loss of fee revenue for the protocol: every agent creation after the attack is free. This is a direct, quantifiable loss (number of post-attack creations × intended cost) and permanently breaks the protocol's business model until the owner notices and re-sets the cost — at which point the attacker can simply zero it again, since the same unrestricted function remains callable.

### PoC

Add the following to a test inheriting `BlueprintTest` from `test/BlueprintV5.t.sol`:

```solidity
function test_AnyoneCanZeroCreationCost() public {
    address attacker = makeAddr("attacker");

    // owner registers token and sets a 100e18 creation cost
    blueprint.addPaymentAddress(address(mockToken));
    blueprint.setCreateAgentTokenCost(address(mockToken), 100e18);

    // attacker zeroes the cost — no owner check stops this
    vm.prank(attacker);
    blueprint.setCreateAgentTokenCost(address(mockToken), 0);

    // attacker creates an agent with zero balance and zero allowance
    vm.prank(attacker);
    bytes32 reqId = blueprint.createAgentWithToken(
        projectId, "proposal", workerAddress, "https://server", address(mockToken)
    );

    // agent created, fee wallet got nothing
    assertEq(mockToken.balanceOf(address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578)), 0);
    assertTrue(reqId != 0);
}
```

### Mitigation

Add the `onlyOwner` modifier (already imported via `OwnableUpgradeable`) to `setCreateAgentTokenCost()`, and audit the sibling function `setUpdateCreateAgentTokenCost()` for the same missing restriction. Additionally, consider disallowing `cost == 0` for enabled payment addresses so free creation can never be configured, even by mistake.
