Synthetic Slop 19

Medium

# Unbounded growth of deploymentIdList via repeated createProjectIDAndDeploymentRequest calls causes DoS of getProjectInfo()

### Summary

`BlueprintCore.createProjectIDAndDeploymentRequest()` appends every newly generated `requestID` to `deploymentIdList[projectDeploymentId]` without any bound or deduplication. Because the function is permissionless, an attacker can call it repeatedly to grow this array arbitrarily, causing `getProjectInfo()` to consume unbounded gas and revert. This breaks a core read path used by integrators and effectively denies service to legitimate users querying their projects.

### Root Cause

In `BlueprintCore.sol`, `createCommonProjectIDAndDeploymentRequest()` performs:

```solidity
deploymentIdList[projectDeploymentId].push(requestID);
```

There is no cap on the number of entries that can be pushed into `deploymentIdList[projectDeploymentId]`, and the function does not check whether the caller has already submitted a deployment request for the project. `getProjectInfo()` then returns the entire array:

```solidity
bytes32[] memory requestDeploymentIDs = deploymentIdList[projects[projectId].requestDeploymentID];
return (projects[projectId].proposedSolverAddr, projects[projectId].requestProposalID, requestDeploymentIDs);
```

An attacker can therefore inflate the array until any call to `getProjectInfo()` runs out of gas.

### Internal Pre-conditions

1. Attacker controls an EOA with enough gas to submit many transactions.
2. Attacker has a `projectId` value to pass to `createProjectIDAndDeploymentRequest()`.
3. `base64Proposal` and `serverURL` are non-empty strings (trivially satisfied by the attacker).

### External Pre-conditions

None. The function is publicly callable and requires no whitelist, NFT, or payment.

### Attack Path

1. Attacker calls `createProjectIDAndDeploymentRequest(projectId, base64Proposal, serverURL)` in a loop.
2. Each call pushes a new `requestID` into `deploymentIdList[projectDeploymentId]`.
3. After enough iterations, the array for the project is large enough that `getProjectInfo(projectId)` exceeds the block gas limit when ABI-encoding the returned `bytes32[]`.
4. Legitimate users and off-chain integrators calling `getProjectInfo()` for that project receive a revert, denying service.

### Impact

Denial of service on `getProjectInfo()`. Any integration that relies on enumerating deployment request IDs for a project will revert, and the project's deployment history becomes unreadable on-chain. Because the attacker only pays gas for their own spam transactions, the cost to the protocol is asymmetric.

### PoC

```solidity
function test_SpamDeploymentRequests() public {
    string memory base64Proposal = "proposal";
    string memory serverURL = "https://example.com";

    // Attacker spams deployment requests for the same project
    for (uint256 i = 0; i < 100; i++) {
        blueprint.createProjectIDAndDeploymentRequest(projectId, base64Proposal, serverURL);
    }

    // getProjectInfo now has to return a 100-element array and reverts
    blueprint.getProjectInfo(projectId);
}
```

### Mitigation

Add a per-project cap on the number of deployment requests, or enforce that a project can only have one active deployment request at a time (e.g., require `projects[projectId].requestDeploymentID == 0` before pushing). Alternatively, return a paginated slice of `deploymentIdList` instead of the full array.
