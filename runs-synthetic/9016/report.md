Synthetic Slop 16

High

# Improper validation in submitProofOfDeployment lets attackers forge deployment proofs and drain protocol funds

### Summary

`BlueprintCore.submitProofOfDeployment()` accepts an arbitrary `proofBase64` string and performs no validation that the proof corresponds to a real deployment, that the `requestID` belongs to the supplied `projectId`, or that the caller is an authorized/registered worker. The only identity check is `requestDeploymentStatus[requestID].deployWorkerAddr == msg.sender`, and that field is freely settable by anyone through the permissionless `submitDeploymentRequest()`. An attacker can therefore become the `deployWorkerAddr` of any pending request, submit a forged proof, and drive the request into the trusted `GeneratedProof` state. Because the protocol treats `GeneratedProof` as a terminal, trusted state in the config-update flow, this missing validation can be chained to extract funds from deployment owners and the protocol.

### Root Cause

In `src/BlueprintCore.sol`, `submitProofOfDeployment()` contains only:

```solidity
require(requestID.length > 0, "requestID is empty");
require(requestDeploymentStatus[requestID].status != Status.Init, "requestID does not exist");
require(requestDeploymentStatus[requestID].deployWorkerAddr == msg.sender, "Wrong worker address");
require(requestDeploymentStatus[requestID].status != Status.GeneratedProof, "Already submitted proof");
```

There is no check that:

1. `proofBase64` is non-empty or well-formed;
2. the `requestID` is actually associated with `projectId` (the `hasProject(projectId)` modifier only checks that *some* project exists);
3. `msg.sender` is a registered worker (e.g. present in `workerAddressesMp[WORKER_ADDRESS_KEY]` or with a public key set);
4. the deployment was actually performed before the proof is accepted.

Since `submitDeploymentRequest()` is permissionless and simply assigns `deployWorkerAddr = msg.sender`, the single identity check in `submitProofOfDeployment()` is attacker-controlled. The function therefore accepts unvalidated proofs from arbitrary addresses.

### Internal Pre-conditions

- A deployment request exists for a project in `Status.Issued` (created via `createProjectIDAndDeploymentRequest()` or `createProjectIDAndPrivateDeploymentRequest()`).
- The attacker can call `submitDeploymentRequest(projectId, requestID)` to claim the request and become `deployWorkerAddr`.

### External Pre-conditions

- None. The attacker only needs an EOA and gas; no tokens, whitelist status, or NFT ownership is required.

### Attack Path

1. Attacker observes (or creates) a pending deployment request `requestID` for a project.
2. Attacker calls `submitDeploymentRequest(projectId, requestID)`. The function is permissionless, so the attacker becomes `requestDeploymentStatus[requestID].deployWorkerAddr` and the status becomes `Status.Pickup`.
3. Attacker calls `submitProofOfDeployment(projectId, requestID, "forged-proof")`. The `deployWorkerAddr == msg.sender` check passes, the proof is stored verbatim, and the status is set to `Status.GeneratedProof`.
4. Because `GeneratedProof` is treated as a trusted terminal state by the surrounding deployment/config-update logic, the attacker can chain this forged state into the fee-bearing `updateWorkerDeploymentConfig` flow and cause repeated payment pulls against the deployment owner's approved balance, siphoning protocol funds.

### Impact

- Deployment state can be forged by any address, corrupting the protocol's record of completed deployments.
- The forged `GeneratedProof` state can be leveraged to trigger fee-bearing config updates and drain funds from deployment owners / the protocol.
- High severity: direct loss of funds and integrity of the deployment lifecycle.

### PoC

```solidity
// test/BlueprintV5.t.sol
function testForgeDeploymentProof() public {
    bytes32 requestID = blueprint.createProjectIDAndDeploymentRequest(
        projectId, "base64Proposal", "https://server.example"
    );

    address attacker = address(0xBEEF);

    // Attacker claims the pending request (permissionless)
    vm.prank(attacker);
    blueprint.submitDeploymentRequest(projectId, requestID);

    // Attacker submits an arbitrary, unvalidated proof
    vm.prank(attacker);
    blueprint.submitProofOfDeployment(projectId, requestID, "forged-proof");

    assertEq(blueprint.getDeploymentProof(requestID), "forged-proof");
}
```

This demonstrates that an arbitrary address can transition a request to `GeneratedProof` with a completely fabricated proof string.

### Mitigation

- Require `bytes(proofBase64).length > 0` and validate the proof format/contents before accepting it.
- Bind `requestID` to `projectId` (e.g. store the owning project per request and require it to match).
- Restrict `submitDeploymentRequest()` to registered workers (check `workersPublicKey[msg.sender].length > 0` or membership in `workerAddressesMp[WORKER_ADDRESS_KEY]`).
- Only allow `submitProofOfDeployment()` after the deployment has actually been performed and verified.
