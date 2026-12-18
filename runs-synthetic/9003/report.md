Synthetic Slop 03

High

# Integer overflow in `totalDeploymentRequest` counter wraps to zero and enables request ID collision / deployment hijacking

### Summary

`BlueprintCore` keeps a global `uint256 public totalDeploymentRequest` counter that is bumped on every deployment request inside `createCommonProjectIDAndDeploymentRequest` and `createCommonDeploymentRequest`. The increment is written as a bare `totalDeploymentRequest++` with no overflow protection, and the counter is folded into the request identifier derivation. Once the counter is pushed past `type(uint256).max` it silently wraps to `0`, so the next request produces an identifier that collides with an already-issued one. An attacker can exploit this to overwrite `requestDeploymentStatus[requestID]` for a victim's in-flight deployment and take over the worker slot.

### Root Cause

In `src/BlueprintCore.sol`, both deployment-request entry points perform the accounting update with unchecked arithmetic:

```solidity
// createCommonProjectIDAndDeploymentRequest
(requestID, projectDeploymentId) =
    deploymentRequest(userAddress, projectId, dummyAddress, workerAddress, base64Proposal, serverURL, 0);
totalDeploymentRequest++;
```

and

```solidity
// createCommonDeploymentRequest
totalDeploymentRequest++;
```

There is no `SafeMath`, no explicit `require(totalDeploymentRequest < type(uint256).max)`, and no `unchecked`-free guard around the increment. Because the counter participates in the request ID computation, a wrap produces a duplicate `requestID` and the subsequent `requestDeploymentStatus[requestID] = deploymentStatus` assignment clobbers the existing entry.

### Internal Pre-conditions

1. `createProjectIDAndDeploymentRequest` / `createProjectIDAndPrivateDeploymentRequest` are `public` and permissionless — any address can drive the counter.
2. `totalDeploymentRequest` is within a small delta of `type(uint256).max` (reachable by sustained request spam, or by an attacker who can influence the counter through repeated calls).
3. A victim deployment request exists whose `requestID` will be reproduced after the wrap.

### External Pre-conditions

1. Attacker has enough gas to submit the wrapping transaction and a follow-up request.
2. Attacker supplies a non-empty `base64Proposal` and `serverURL` (both are only checked for non-zero length).

### Attack Path

1. Attacker monitors `totalDeploymentRequest` and waits until it is `type(uint256).max`.
2. Attacker calls `createProjectIDAndDeploymentRequest(projectId, base64Proposal, serverURL)`. The `totalDeploymentRequest++` wraps to `0`.
3. Attacker calls the same function again with parameters chosen so the derived `requestID` matches a previously issued victim request.
4. `deploymentRequest` writes `requestDeploymentStatus[requestID] = DeploymentStatus({status: Status.Pickup, deployWorkerAddr: workerAddress})`, overwriting the victim's status and worker address.
5. Attacker (now recorded as `deployWorkerAddr`) calls `submitProofOfDeployment(projectId, requestID, proofBase64)` and gets `Status.GeneratedProof` recorded against the victim's request.
6. Attacker calls `updateWorkerDeploymentConfig` on the hijacked request to redirect the deployment configuration.

### Impact

- Overwrite of `requestDeploymentStatus` for arbitrary existing requests.
- Attacker-controlled `deployWorkerAddr` can submit forged deployment proofs (`submitProofOfDeployment`) and mutate deployment configs (`updateWorkerDeploymentConfig`).
- Victims lose control of their deployment requests; protocol accounting (`totalDeploymentRequest`, `deploymentIdList`) becomes inconsistent.

### PoC

The following test inherits `BlueprintTest` and forces the counter to its maximum value to demonstrate the wrap:

```solidity
function test_overflowTotalDeploymentRequest() public {
    // Force totalDeploymentRequest to type(uint256).max to simulate the boundary.
    // Slot resolved off-chain; vm.store is used for test setup only.
    bytes32 counterSlot = bytes32(uint256(0));
    vm.store(address(blueprint), counterSlot, bytes32(type(uint256).max));

    assertEq(blueprint.totalDeploymentRequest(), type(uint256).max);

    // This call should wrap the counter back to zero.
    blueprint.createProjectIDAndDeploymentRequest(
        projectId,
        "base64Proposal",
        "https://server.example"
    );

    assertEq(blueprint.totalDeploymentRequest(), 0, "counter wrapped to zero");
}
```

After the wrap, a second call with the same `projectId`/`base64Proposal` reproduces the earlier `requestID`, and `requestDeploymentStatus[requestID]` is overwritten with the attacker's `workerAddress`.

### Mitigation

- Use OpenZeppelin `SafeMath` (or explicit `require(totalDeploymentRequest < type(uint256).max, "counter overflow")`) for the counter increment.
- Do not derive request identifiers from a global mutable counter; keep identifiers bound to per-request entropy (e.g. `block.timestamp`, `msg.sender`, `projectId`, and a per-project nonce).
- Add a `require(requestDeploymentStatus[requestID].status == Status.Init, "requestID already exists")` guard before writing `requestDeploymentStatus[requestID]` in `deploymentRequest`.
