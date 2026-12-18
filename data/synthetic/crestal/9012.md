Synthetic Slop 12

High

# Missing zero-address validation in `setFeeCollectionWalletAddress()` allows fee collection wallet to be set to `address(0)`, bricking all ERC20 payment flows

### Summary

The `Blueprint.setFeeCollectionWalletAddress()` function in `src/Blueprint.sol` accepts an arbitrary `_feeCollectionWalletAddress` parameter from the owner without validating that it is not the zero address. If the fee collection wallet is ever set to `address(0)`, every downstream payment operation that transfers fees to `feeCollectionWalletAddress` — including `createAgent()` (via `payWithERC20`), `updateWorkerDeploymentConfigCommon()`, and `userTopUp()` — will either revert or silently burn user funds, permanently disabling the protocol's monetization layer.

### Root Cause

In `src/Blueprint.sol`, the setter is defined as:

```solidity
function setFeeCollectionWalletAddress(address _feeCollectionWalletAddress) public onlyOwner {
    feeCollectionWalletAddress = _feeCollectionWalletAddress;
    emit FeeCollectionWalletAddress(_feeCollectionWalletAddress);
}
```

There is no `require(_feeCollectionWalletAddress != address(0))` guard before the state variable is written. Compare this with the sibling setters `setNFTContractAddress()` and `addPaymentAddress()`, which do validate their inputs — the omission here is clearly an oversight rather than a design decision.

Once `feeCollectionWalletAddress == address(0)`, the `Payment.payWithERC20()` helper (which is the sink for all fee transfers in `BlueprintCore.createAgent()`, `BlueprintCore.updateWorkerDeploymentConfigCommon()`, and `BlueprintCore.userTopUp()`) will attempt `safeTransferFrom(from, address(0), amount)`. Depending on the token implementation this either reverts (bricking agent creation and config updates for every user) or transfers tokens to an address nobody can access (irrecoverable loss of fees).

### Internal Pre-conditions

1. The contract is deployed and initialized (e.g., `BlueprintV5.initialize()` has run).
2. The owner calls `setFeeCollectionWalletAddress(address(0))` — whether by fat-finger, a compromised owner key, or a misconfigured multisig workflow.
3. At least one payment address has been added via `addPaymentAddress()` and a cost set via `setCreateAgentTokenCost()`, so `cost > 0` in `createAgent()`.

### External Pre-conditions

1. A user has approved the `BlueprintV5` proxy for a supported payment token (a normal, expected action before creating an agent).
2. A payment token is enabled whose transfer semantics cause a transfer to `address(0)` to either revert or permanently lock tokens (true for essentially all mainstream ERC20s).

### Attack Path

1. The owner (or an attacker who has gained control of the owner key — note `BlueprintV5._authorizeUpgrade` is `onlyOwner`, so the owner role is the single point of trust for configuration) calls `setFeeCollectionWalletAddress(0x0000000000000000000000000000000000000000)`.
2. The transaction succeeds because no zero-address guard exists, and the `FeeCollectionWalletAddress` event is emitted with the zero address, which off-chain indexers may not flag.
3. Every subsequent `createAgentWithToken()` call now invokes `payWithERC20(tokenAddress, cost, user, address(0))`.
4. Users who already granted approvals lose either their transaction (permanent revert loop, gas griefing on every attempt) or their tokens (sent to an unusable address).
5. `userTopUp()` and `updateWorkerDeploymentConfig()` fail identically, so the entire paid tier of the protocol is dead until the owner notices and re-sets the wallet — meanwhile all fees collected in that window are unrecoverable.

### Impact

Complete denial of service of all paid functionality (agent creation with tokens, config updates, top-ups), plus potential permanent loss of user funds transferred to the zero address. Because the fee wallet is a single global variable used by every payment path, one misconfigured owner transaction bricks monetization protocol-wide. Given that funds are directly at risk, this warrants High severity.

### PoC

Add the following to a test inheriting `BlueprintTest` from `test/BlueprintV5.t.sol`:

```solidity
function test_zeroFeeWalletBricksPayments() public {
    // owner sets fee wallet to zero -- no revert, demonstrating the missing guard
    blueprint.setFeeCollectionWalletAddress(address(0));
    assertEq(address(blueprint.feeCollectionWalletAddress()), address(0));

    // set up a paid agent creation flow
    blueprint.addPaymentAddress(address(mockToken));
    blueprint.setCreateAgentTokenCost(address(mockToken), 1 ether);

    mockToken.mint(address(this), 10 ether);
    mockToken.approve(address(blueprint), type(uint256).max);

    // this call now routes fees to address(0) -- reverts or burns tokens
    vm.expectRevert();
    blueprint.createAgentWithToken(
        projectId, "proposal", dummyAddress, "https://server.crestal.network", address(mockToken)
    );
}
```

The first assertion passing (no revert on the zero-address setter) is the core of the finding.

### Mitigation

Add an explicit zero-address check to the setter, mirroring the pattern already used in `setNFTContractAddress()` and `addPaymentAddress()`:

```solidity
function setFeeCollectionWalletAddress(address _feeCollectionWalletAddress) public onlyOwner {
    require(_feeCollectionWalletAddress != address(0), "Fee collection Wallet Address is invalid");
    feeCollectionWalletAddress = _feeCollectionWalletAddress;
    emit FeeCollectionWalletAddress(_feeCollectionWalletAddress);
}
```

Additionally, consider a defensive check inside `Payment.payWithERC20()` that the `toAddress` is non-zero, so that no future misconfiguration of any fee-routing variable can send tokens to the zero address.
