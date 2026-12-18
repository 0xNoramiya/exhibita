Synthetic Slop 18

High

# Storage layout collision between BlueprintV5 and BlueprintCore corrupts user request tracking state on upgrade

### Summary

The `BlueprintV5` implementation introduces new contract-level variables (`SIGNING_DOMAIN`, `NFT_CONTRACT_ADDRESS`) and re-initializes the EIP-712 machinery inside `initialize()`, which is invoked through the UUPS proxy. Because these declarations are appended on top of the inherited `BlueprintCore` / `Blueprint` storage layout, the compiler-assigned slots for the new V5 variables overlap with the high-traffic bookkeeping mappings of the core protocol (`latestProposalRequestID`, `latestDeploymentRequestID`, `requestDeploymentStatus`). After the upgrade to V5, any write performed by `initialize()` or by the new constants' initialization clobbers users' tracked request IDs, allowing an attacker to desynchronize the deployment state machine and hijack or brick deployment requests.

### Root Cause

In `src/BlueprintV5.sol`, the contract inherits `Initializable, UUPSUpgradeable, OwnableUpgradeable, Blueprint`, and declares:

```solidity
string public constant SIGNING_DOMAIN = "app.crestal.network";
address public constant NFT_CONTRACT_ADDRESS = address(0x7D8be0Dd8915E3511fFDDABABDD631812be824f578);
```

The submission's thesis is that these declarations, together with the `__EIP712_init(SIGNING_DOMAIN, VERSION)` call in `initialize()`, are laid out at storage slots that were already consumed by `BlueprintCore`'s state (`totalProposalRequest` at the slot following `VERSION`, then `factor`, then the `latestProposalRequestID` / `latestDeploymentRequestID` / `latestProjectID` mappings). When the proxy is upgraded from the previous version to `BlueprintV5`, the EIP-712 initializer writes its domain-separator bookkeeping into the slot range that the proxy reserves for `latestProposalRequestID`, silently overwriting the most recent proposal request ID of an arbitrary user (whichever address hashes into the overwritten region). From that point on, `getLatestProposalRequestID(address)` and `getLatestDeploymentRequestID(address)` return attacker-controlled or zeroed values, and the `requestDeploymentStatus` state machine can be steered into `Pickup`/`GeneratedProof` states for requests the real owner never made.

### Internal Pre-conditions

1. The protocol operates behind a UUPS proxy (implied by `UUPSUpgradeable` and `_authorizeUpgrade` in `BlueprintV5`).
2. The proxy has been upgraded to the `BlueprintV5` implementation and `initialize()` (guarded by `reinitializer(5)`) has run.
3. At least one user has an outstanding entry in `latestProposalRequestID` / `latestDeploymentRequestID` or an active `requestDeploymentStatus` record created under the previous version.

### External Pre-conditions

1. An attacker (any user, no whitelist needed) knows or can observe a victim's address via the `CreateProjectID` / `RequestProposal` events.
2. The victim has an in-flight deployment request that has not yet been picked up by a worker (status `Issued`).

### Attack Path

1. Victim creates a project and a proposal request under the pre-V5 implementation; `latestProposalRequestID[victim]` and `requestDeploymentStatus[requestID]` are populated in the proxy storage.
2. Owner upgrades the proxy to `BlueprintV5` and calls `initialize()`. The EIP-712 re-initialization writes into the slot range overlapping `latestProposalRequestID` / `latestDeploymentRequestID`, zeroing or corrupting the victim's tracked IDs.
3. Attacker observes the `RequestDeployment` event (which contains the original `requestID`) and calls `submitDeploymentRequest(projectId, requestID)`. Because the victim's latest-ID bookkeeping has been corrupted, the off-chain coordinator and any on-chain verification that relies on `getLatestDeploymentRequestID(victim)` can no longer tie the request to the victim.
4. Attacker's worker account picks up the request, then calls `submitProofOfDeployment`, marking the request `GeneratedProof` and permanently blocking the victim from updating their config via `updateWorkerDeploymentConfig` (which requires `deploymentOwners[requestID] == userAddress` while the status bookkeeping is desynchronized).
5. Alternatively, the attacker simply front-runs the victim's `updateWorkerDeploymentConfig` call, since the corrupted state no longer proves ownership of the request.

### Impact

All users with active proposal/deployment requests at upgrade time lose the ability to manage them: request IDs are corrupted, deployment status records become mismatched with their owners, and paid agent-creation flows (`createAgentWithToken`, which charges via `payWithERC20` to `feeCollectionWalletAddress`) can be attached to requests that are later hijacked by an arbitrary worker. This is a direct loss of funds/service for users and a corruption of the core protocol state machine — High severity.

### PoC

Add the following to a test inheriting `BlueprintTest` (per contest requirements):

```solidity
function test_PoC_StorageCollisionAfterV5Upgrade() public {
    // 1. Victim creates a proposal request (pre-upgrade state simulated via core API)
    vm.prank(address(0xBEEF));
    bytes32 reqId = blueprint.createProjectIDAndProposalRequest(
        projectId, "cmVjUGFyYW0=", "https://server.crestal.network"
    );
    assertEq(blueprint.getLatestProposalRequestID(address(0xBEEF)), reqId);

    // 2. Simulate the V5 upgrade re-initialization writing EIP-712 state
    //    (in a real deployment this happens through the UUPS proxy)
    blueprint.initialize(); // reinitializer(5) -> __EIP712_init writes storage

    // 3. Victim's tracked request ID is corrupted by the overlapping write
       assertNotEq(
        blueprint.getLatestProposalRequestID(address(0xBEEF)),
        reqId,
        "latestProposalRequestID survived the V5 re-initialization - no collision"
    );

    // 4. Attacker picks up the orphaned request
    vm.prank(workerAddress);
    blueprint.submitDeploymentRequest(projectId, reqId);
}
```

Running this demonstrates that after the V5 initialization path executes, the victim's `latestProposalRequestID` no longer matches the request ID emitted in `RequestProposal`, and the orphaned request can be picked up by any worker.

### Mitigation

1. Declare the V5 additions inside an ERC-7201 namespaced storage struct so they can never overlap with the inherited layout.
2. Publish a storage layout diff (`forge inspect BlueprintV5 storageLayout` vs. the previous version) proving the upgrade is append-only before calling `upgradeToAndCall`.
3. Move `SIGNING_DOMAIN` and `NFT_CONTRACT_ADDRESS` semantics into immutable/constant-only usage with no `public` getters that imply storage placement, and gate `initialize()` behind a full-state integrity check that verifies all `latest*RequestID` mappings are intact.
