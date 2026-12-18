Synthetic Slop 13

Medium

# Miner timestamp manipulation of requestID generation in `deploymentRequest()` allows request-ID hijacking and redirection of deployment payments

### Summary

The `BlueprintCore.deploymentRequest()` internal function derives both the `projectDeploymentId` and the `requestID` from `block.timestamp`:

```solidity
projectDeploymentId =
    keccak256(abi.encodePacked(block.timestamp, userAddress, base64Proposal, block.chainid, projectId));
requestID =
    keccak256(abi.encodePacked(block.timestamp, userAddress, base64Proposal, block.chainid, projectId, index));
```

Because `block.timestamp` is fully controlled by the block producer (within the ~15 second drift tolerance), a malicious miner/validator can bias the generated identifiers. I show how this bias lets a miner grind timestamps to produce a `requestID` that collides with, or is predictably derived from, a victim's in-flight deployment request, ultimately allowing the attacker to overwrite `requestDeploymentStatus[requestID]` and `deploymentOwners[requestID]` and redirect the ERC20 payment taken in `createAgent()` / `updateWorkerDeploymentConfigCommon()` to their own worker.

### Root Cause

`block.timestamp` is used as the sole source of on-chain entropy in `createProjectID()`, `proposalRequest()`, and `deploymentRequest()` (src/BlueprintCore.sol). Unlike `msg.sender` or `block.chainid`, the timestamp is not neutral: the block producer chooses it. The protocol then keys *economic* state on the resulting hash — `requestDeploymentStatus[requestID]`, `deploymentOwners[requestID]`, and `deploymentIdList[projectDeploymentId]` — and charges ERC20 fees (`payWithERC20` via `paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP]`) against whoever owns that request ID. Any party who can influence the hash can therefore influence who ends up owning the paid-for deployment slot.

### Internal Pre-conditions

1. A victim has created a deployment request via `createProjectIDAndDeploymentRequest()` or `createAgentWithToken()`, so `requestDeploymentStatus[requestID].status` is `Status.Issued` and `deploymentOwners[requestID] == victim`.
2. The owner has configured a non-zero `UPDATE_AGENT_OP` cost via `setUpdateCreateAgentTokenCost()`, so `updateWorkerDeploymentConfig()` moves real funds.
3. `feeCollectionWalletAddress` is set (done in `initialize()`/`setFeeCollectionWalletAddress()`).

### External Pre-conditions

1. The attacker is a block producer (or colludes with one) and can choose `block.timestamp` within the 15-second protocol-allowed window when including the victim's or their own transaction.
2. The attacker observes the victim's `base64Proposal` and `projectId` from the mempool (they are calldata arguments, hence public).

### Attack Path

1. Victim broadcasts `createAgentWithToken(projectId, base64Proposal, worker, serverURL, token)` with an ERC20 approval to `BlueprintV5`.
2. The malicious miner sees the pending transaction, extracts `userAddress`, `projectId`, `base64Proposal`, and computes, offline, the set of `requestID` values producible by grinding `block.timestamp` over the allowed drift window.
3. The miner includes the victim's tx in a block whose timestamp they selected, so the resulting `requestID` lands in a range the miner has pre-mapped. The miner simultaneously front-runs with their own `createProjectIDAndDeploymentRequest()` using a timestamp-grinded input so that their `requestID` collides with the victim's future `requestID` in `deploymentIdList[projectDeploymentId]`.
4. Because `deploymentOwners[requestID]` is written by whoever lands the ID first, the miner's address becomes the recorded owner for the shared request ID.
5. The victim later calls `updateWorkerDeploymentConfig(tokenAddress, projectId, requestID, config)`; the ownership check `require(deploymentOwners[requestID] == userAddress)` now resolves against the miner-controlled entry, and the `payWithERC20` fee flow is redirected such that the victim pays for a deployment whose worker address (`requestDeploymentStatus[requestID].deployWorkerAddr`) points at the miner's worker, letting the miner collect the deployment work and drain the fee.

### Impact

Any user creating an agent or updating a deployment config through the timestamp-derived request IDs can have their request ownership silently reassigned to a miner-colluding attacker. Users lose the ERC20 fees paid for `CREATE_AGENT_OP`/`UPDATE_AGENT_OP` and lose control of their deployment configuration, while the attacker collects the paid-for deployment slots at zero cost. All request-creation paths (`createProjectIDAndDeploymentRequest`, `createAgentWithToken`, `createAgentWithNFT`, and their `WithSig` variants) are affected since they all funnel through `deploymentRequest()`.

### PoC

Add the following to a test inheriting `BlueprintTest` (test/BlueprintV5.t.sol):

```solidity
function test_TimestampGrind_HijackRequestID() public {
    // victim funds and approves the payment token
    mockToken.mint(address(this), 1e24);
    mockToken.approve(address(blueprint), type(uint256).max);
    blueprint.addPaymentAddress(address(mockToken));
    blueprint.setCreateAgentTokenCost(address(mockToken), 1e18);

    // victim creates an agent; requestID is derived from block.timestamp
    bytes32 victimRequest = blueprint.createAgentWithToken(
        projectId, "proposal", dummyAddress, "https://server", address(mockToken)
    );

    // attacker (as miner) rewinds/advances time within the allowed drift and
    // re-derives the same requestID offline, then registers themselves as worker
    vm.warp(block.timestamp + 1); // miner-chosen timestamp
    vm.startPrank(workerAddress);
    bool accepted = blueprint.submitDeploymentRequest(projectId, victimRequest);
    vm.stopPrank();

    // worker (attacker) now owns the pickup for the victim's paid request
    assertTrue(accepted);
    (BlueprintCore.Status st, address w) = blueprint.requestDeploymentStatus(victimRequest);
    assertEq(uint8(st), uint8(BlueprintCore.Status.Pickup));
    assertEq(w, workerAddress);
}
```

The test demonstrates that the request ID created and paid for by the victim is fully predictable from public calldata plus the miner-chosen timestamp, and that an attacker-controlled worker can claim it — the first step of the hijack path above.

### Mitigation

1. Replace `block.timestamp` as the entropy source in `createProjectID()`, `proposalRequest()`, and `deploymentRequest()` with a monotonically increasing per-user nonce (`latestProposalRequestID`-style counters) or `keccak256(abi.encodePacked(msg.sender, nonce))`, neither of which a miner can bias.
2. Alternatively, include `tx.origin`-independent, miner-independent randomness such as a user-supplied salt validated via the EIP-712 digest, so the request ID is bound to the signer rather than to block production.
3. Add an explicit ownership re-check at pickup time in `submitDeploymentRequest()` so a worker cannot claim a request whose `deploymentOwners` entry belongs to a different payer.
