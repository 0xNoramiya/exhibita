Synthetic Slop 2-20

High

# Blacklisted worker permanently bricks agent config updates via USDC fee payout in updateWorkerDeploymentConfig

### Summary

`BlueprintCore.updateWorkerDeploymentConfig()` pays the `UPDATE_AGENT_OP` fee directly to the worker that picked up the deployment (`requestDeploymentStatus[requestID].deployWorkerAddr`). If the payment token is a blacklistable token such as USDC and that worker address is blacklisted by Circle (e.g. sanctions / compliance freeze), every `safeTransferFrom` to the worker reverts, permanently denying the deployment owner the ability to update their agent configuration and trapping them out of the service they already paid for.

### Root Cause

In `updateWorkerDeploymentConfigCommon()` (BlueprintCore.sol), after the ownership check:

```solidity
uint256 cost = paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP];
if (cost > 0) {
    payWithERC20(tokenAddress, cost, userAddress, requestDeploymentStatus[requestID].deployWorkerAddr);
}
```

The fee recipient is the worker address stored in the deployment status. USDC (and other compliance tokens like USDT) implement a `blacklist(address)` mapping that causes `transfer`/`transferFrom` to revert when the *recipient* is blacklisted. Because the worker is an arbitrary, permissionless party (anyone can call `setWorkerPublicKey()` and then `submitDeploymentRequest()` to claim a request), the protocol's payment rail depends on a third-party address never being frozen.

### Internal Pre-conditions

1. Owner adds USDC via `addPaymentAddress()` and sets a non-zero `UPDATE_AGENT_OP` cost via `setUpdateCreateAgentTokenCost()`.
2. A user creates an agent with `createAgentWithToken()` (or the sig variant), producing a `requestID` in `Status.Issued`.
3. An attacker/worker calls `submitDeploymentRequest(projectId, requestID)`, setting `deployWorkerAddr = attacker` and status to `Pickup`.

### External Pre-conditions

1. The worker address is blacklisted on USDC (Circle freezes it for sanctions, fraud, or the worker self-freezes by being a sanctioned entity from the start).
2. The user has approved the Blueprint proxy to spend USDC.

### Attack Path

1. Attacker registers as a worker with `setWorkerPublicKey()` — no vetting required.
2. Attacker front-runs or simply picks up an open deployment request via `submitDeploymentRequest()`, becoming `deployWorkerAddr` for that `requestID`.
3. Circle blacklists the attacker's address (or the attacker deliberately uses an already-blacklisted address, since `submitDeploymentRequest` performs no token interaction and works fine for a blacklisted address).
4. The deployment owner now calls `updateWorkerDeploymentConfig(USDC, projectId, requestID, newConfig)`.
5. `payWithERC20(USDC, cost, user, attacker)` executes `token.safeTransferFrom(user, attacker, cost)`, which reverts inside USDC's blacklist check.
6. The entire `updateWorkerDeploymentConfig` transaction reverts. The owner can never update the config for this `requestID`; the `UpdateDeploymentConfig` event is never emitted, so the worker/off-chain infra never receives the new configuration. The user's agent is stuck with a stale config and their prior create fee is effectively lost value.

Note the attacker loses nothing: picking up a request costs zero tokens, and a blacklisted address can still call `submitDeploymentRequest` because that path never touches the ERC20.

### Impact

Permanent denial of service on `updateWorkerDeploymentConfig` for every request picked by a blacklisted worker. Users who paid the `CREATE_AGENT_OP` fee lose access to the update functionality they are entitled to, and the protocol's reputation rail (`workerReputation`) is unaffected, so the malicious worker can repeat this for every open request. With USDC as the primary payment token this is a systemic liveness failure of the paid update flow.

### PoC

```solidity
contract BlacklistUSDC is MockERC20 {
    mapping(address => bool) public blacklisted;
    function blacklist(address a) public { blacklisted[a] = true; }
    function safeTransferFrom(address s, address r, uint256 a) public override returns (bool) {
        require(!blacklisted[s] && !blacklisted[r], "USDC: blacklisted");
        return super.safeTransferFrom(s, r, a);
    }
}

function test_BlacklistedWorker_BricksUpdateConfig() public {
    BlacklistUSDC usdc = new BlacklistUSDC();
    blueprint.addPaymentAddress(address(usdc));
    blueprint.setCreateAgentTokenCost(address(usdc), 10e6);
    blueprint.setUpdateCreateAgentTokenCost(address(usdc), 5e6);

    usdc.mint(alice, 100e6);
    vm.prank(alice);
    usdc.approve(address(blueprint), type(uint256).max);

    vm.prank(alice);
    bytes32 rid = blueprint.createAgentWithToken(projectId, "proposal", dummyAddress, "https://server", address(usdc));

    // attacker worker picks up the request
    vm.prank(attacker);
    blueprint.submitDeploymentRequest(projectId, rid);

    // Circle freezes the attacker
    usdc.blacklist(attacker);

    // alice can no longer update her agent config
    vm.prank(alice);
    vm.expectRevert("USDC: blacklisted");
    blueprint.updateWorkerDeploymentConfig(address(usdc), projectId, rid, "newConfig");
}
```

The last call reverts, demonstrating the permanent DoS.

### Mitigation

Route the `UPDATE_AGENT_OP` fee to the protocol's `feeCollectionWalletAddress` instead of the worker, and settle worker payouts through a separate pull-based withdrawal flow that isolates a frozen worker's own earnings. Additionally, consider allowing the deployment owner to reassign or cancel a request whose worker is unresponsive/frozen.
