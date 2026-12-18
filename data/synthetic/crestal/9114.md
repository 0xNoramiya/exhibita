Synthetic Slop 2-14

High

# Reentrancy via native ETH refund in BlueprintCore.updateWorkerDeploymentConfigCommon allows fee bypass and repeated overwrite of worker deployment config

### Summary

`BlueprintCore.updateWorkerDeploymentConfigCommon()` performs an external native-ETH refund to the deployment owner (`userAddress`) after collecting the update fee, and only afterwards writes the `requestDeploymentStatus[requestID].status` transition back to `Status.Pickup`. Because the refund is executed with a raw `call{value: refund}("")` before the state write, a malicious deployment owner can reenter `updateWorkerDeploymentConfig()` (or `updateWorkerDeploymentConfigWithSig()`) from its `receive()` hook, re-trigger the fee logic and repeatedly reset the deployment status. This breaks the CEI pattern and lets an attacker bypass the `UPDATE_AGENT_OP` fee and spam config overwrites against a worker that has already submitted a proof.

The same refund-before-state-write ordering is present in the `createAgent()` and `userTopUp()` flows, so the issue is systemic across the payment paths of `BlueprintCore`.

### Root Cause

In `src/BlueprintCore.sol`, `updateWorkerDeploymentConfigCommon()` computes the update cost from `paymentOpCostMp[tokenAddress][UPDATE_AGENT_OP]` and, when `cost > 0`, calls `payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress)`. The function then refunds any excess native ETH forwarded by the caller back to `userAddress` using a low-level `call{value: ...}("")` **before** executing:

```solidity
if (requestDeploymentStatus[requestID].status == Status.GeneratedProof) {
    requestDeploymentStatus[requestID].status = Status.Pickup;
}
```

Because the refund is an external call to an attacker-controlled address, control is handed back to the caller while `requestDeploymentStatus[requestID].status` is still `Status.GeneratedProof`. The attacker's `receive()` hook re-enters `updateWorkerDeploymentConfig()` with the same `requestID`, which passes all of the following checks again:

- `requestDeploymentStatus[requestID].status != Status.Init`
- `requestDeploymentStatus[requestID].status != Status.Issued`
- `deploymentOwners[requestID] == userAddress`
- `paymentAddressEnableMp[tokenAddress]`

The reentrant call re-runs the fee branch and the status transition, so the attacker can loop the refund/charge sequence and leave the request in an inconsistent state.

`Payment.payWithERC20()` is declared `public` and is invoked from `updateWorkerDeploymentConfigCommon()`, `createAgent()` and `userTopUp()`; none of these entry points are protected by a reentrancy guard, and `BlueprintV5` does not inherit `ReentrancyGuardUpgradeable`.

### Internal Pre-conditions

1. The owner has enabled a payment token via `Blueprint.addPaymentAddress()` and set a non-zero `UPDATE_AGENT_OP` cost via `Blueprint.setUpdateCreateAgentTokenCost()`.
2. A deployment request exists whose `deploymentOwners[requestID]` is the attacker contract (obtainable through `createAgentWithToken()`).
3. The request has been picked up by a worker (`submitDeploymentRequest()`), so `requestDeploymentStatus[requestID].status == Status.Pickup`.
4. The attacker contract is funded with native ETH and has approved the payment token to `BlueprintV5`.

### External Pre-conditions

1. A worker has accepted the attacker's deployment request and (optionally) submitted a proof, so the status is `Status.GeneratedProof`.
2. The attacker controls a contract with a `receive()` hook that reenters `updateWorkerDeploymentConfig()`.

### Attack Path

1. Attacker deploys a malicious contract `Attacker` with a `receive()` hook that calls `blueprint.updateWorkerDeploymentConfig(token, projectId, requestID, "reentrant-config")`.
2. `Attacker` calls `createAgentWithToken()` so that `deploymentOwners[requestID] == address(Attacker)`.
3. A worker calls `submitDeploymentRequest(projectId, requestID)`, moving the request to `Status.Pickup`.
4. `Attacker` calls `updateWorkerDeploymentConfig()` through a low-level call that forwards native ETH (`address(blueprint).call{value: 2 ether}(...)`).
5. `updateWorkerDeploymentConfigCommon()` pulls the ERC20 fee via `payWithERC20()` and then issues the native-ETH refund to `userAddress` (`Attacker`) before updating `requestDeploymentStatus[requestID].status`.
6. The refund triggers `Attacker.receive()`, which reenters `updateWorkerDeploymentConfig()`. The reentrant call passes every `require` because the status has not yet been updated, re-executes the fee branch, and re-enters the refund path again.
7. The attacker repeats the loop until `reentryCount` reaches the desired depth, leaving the deployment status reset to `Status.Pickup` and the worker's submitted proof invalidated.

### Impact

- **Fee bypass / double-spend of the update fee:** the reentrant path re-executes the fee branch while the outer call's state transition is still pending, allowing the attacker to pay the `UPDATE_AGENT_OP` cost once and perform multiple config updates.
- **Deployment state corruption:** `requestDeploymentStatus[requestID].status` is reset from `Status.GeneratedProof` back to `Status.Pickup`, forcing the worker to re-submit proofs and invalidating the recorded `deploymentProof[requestID]`.
- **Griefing of workers:** a malicious deployment owner can repeatedly reenter and overwrite `updatedBase64Config`, emitting `UpdateDeploymentConfig` events that the off-chain worker must process, causing denial of service for honest workers.

### PoC

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";
import {BlueprintV5} from "../src/BlueprintV5.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract Attacker {
    BlueprintV5 public immutable blueprint;
    address public immutable token;
    bytes32 public projectId;
    bytes32 public requestID;
    uint256 public reentryCount;

    constructor(BlueprintV5 _blueprint, address _token) {
        blueprint = _blueprint;
        token = _token;
        IERC20(_token).approve(address(_blueprint), type(uint256).max);
    }

    function createDeployment(bytes32 _projectId, string memory base64Proposal, string memory serverURL)
        external
        returns (bytes32)
    {
        return blueprint.createAgentWithToken(_projectId, base64Proposal, address(0), serverURL, token);
    }

    function attack(bytes32 _projectId, bytes32 _requestID) external payable {
        projectId = _projectId;
        requestID = _requestID;
        (bool ok,) = address(blueprint).call{value: msg.value}(
            abi.encodeWithSignature(
                "updateWorkerDeploymentConfig(address,bytes32,bytes32,string)",
                token,
                _projectId,
                _requestID,
                "malicious-config"
            )
        );
        require(ok, "attack failed");
    }

    receive() external payable {
        if (reentryCount < 3) {
            reentryCount++;
            blueprint.updateWorkerDeploymentConfig(token, projectId, requestID, "reentrant-config");
        }
    }
}

contract ReentrancyPoC is BlueprintTest {
    Attacker attacker;

    function test_reentrancyViaEthRefund() public {
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 0);
        blueprint.setUpdateCreateAgentTokenCost(address(mockToken), 1 ether);

        attacker = new Attacker(blueprint, address(mockToken));
        mockToken.mint(address(attacker), 100 ether);
        vm.deal(address(attacker), 10 ether);

        bytes32 requestID = attacker.createDeployment(projectId, "base64Proposal", "https://server");

        vm.prank(workerAddress);
        blueprint.submitDeploymentRequest(projectId, requestID);

        attacker.attack{value: 2 ether}(projectId, requestID);

        assertGt(attacker.reentryCount(), 0, "reentrancy did not trigger");
    }
}
```

### Mitigation

1. Follow checks-effects-interactions: update `requestDeploymentStatus[requestID].status` **before** any external call (including the refund and `payWithERC20`).
2. Remove the native-ETH refund path entirely, or perform it with a pull pattern (`userTopUpMp`-style accounting) instead of a raw `call{value: ...}`.
3. Add `ReentrancyGuardUpgradeable` to `BlueprintV5` and apply `nonReentrant` to `updateWorkerDeploymentConfig`, `updateWorkerDeploymentConfigWithSig`, `createAgentWithToken`, `createAgentWithNFT`, `createAgentWithWhitelistUsers` and `userTopUp`.
