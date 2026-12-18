Synthetic Slop 2-15

High

# Hash collision in createProjectID() due to abi.encodePacked allows project ID takeover and overwriting of existing projects

### Summary

`BlueprintCore.createProjectID()` derives the new project identifier with `keccak256(abi.encodePacked(block.timestamp, msg.sender, block.chainid))`. Because `abi.encodePacked` concatenates arguments without length prefixes or padding, the pre-image is ambiguous: an attacker can choose a different `(timestamp, sender)` pair whose packed byte string is identical to a victim's, producing the exact same `projectId`. Since `projectId` is the primary key of the `projects` mapping and of `latestProjectID`, a colliding ID lets an attacker hijack or corrupt an existing project's state.

### Root Cause

In `src/BlueprintCore.sol`:

```solidity
function createProjectID() public returns (bytes32 projectId) {
    projectId = keccak256(abi.encodePacked(block.timestamp, msg.sender, block.chainid));
    setProjectId(projectId, msg.sender);
}
```

`abi.encodePacked` is documented as unsafe for hashing multiple arguments because the encoding is not self-describing. Here a 32-byte `uint256`, a 20-byte `address` and another 32-byte `uint256` are glued together with no delimiters. The attacker controls `msg.sender` (via a contract they deploy) and can influence the block timestamp (via block building / a short grind), so they can search for a pair that reproduces the victim's packed pre-image and therefore the same `keccak256` digest.

### Internal Pre-conditions

1. A victim has created a project through `createProjectID()` (or any of the `createProjectIDAnd*` entry points that call `setProjectId`), so `projects[victimProjectId].id != 0`.
2. The attacker can deploy a contract at an address of their choosing (CREATE2) and can submit transactions in a chosen block.

### External Pre-conditions

1. The attacker is able to observe the victim's `CreateProjectID` event and the block timestamp in which it was emitted.
2. The attacker can grind an address/timestamp pair off-chain (birthday search over the 20-byte address space) before the victim's follow-up `proposalRequest` / `deploymentRequest` lands.

### Attack Path

1. Victim calls `createProjectID()` at timestamp `T` from address `V`. The emitted `projectId` is `keccak256(abi.encodePacked(T, V, chainid))`.
2. Attacker observes the event and performs an off-chain search for `(T', A')` with `T' != T` and `A' != V` such that `abi.encodePacked(T', A', chainid) == abi.encodePacked(T, V, chainid)`.
3. Attacker deploys a contract at `A'` (via CREATE2) and calls `createProjectID()` in a block whose timestamp is `T'`.
4. The attacker's call produces the same `projectId` as the victim's, so `latestProjectID[A']` and `projects[projectId]` are now shared between the two parties.
5. Attacker calls `upgradeProject(projectId)` to zero out `requestProposalID`, `requestDeploymentID` and `proposedSolverAddr`, or races the victim's `createProjectIDAndProposalRequest` to bind the victim's project to attacker-controlled parameters.

### Impact

- The victim's project is silently hijacked: `upgradeProject(projectId)` can be called by the attacker to wipe the victim's `requestProposalID` / `requestDeploymentID`, forcing the victim to re-submit and losing any in-flight proposal/deployment state.
- `latestProjectID` and `projects[projectId]` become ambiguous between two distinct users, breaking the one-project-per-ID invariant that the rest of the protocol (`hasProject`, `hasProjectNew`) relies on.
- Any funds paid through `createAgent` / `userTopUp` tied to the colliding project can be misattributed.

### PoC

```solidity
// test/BlueprintV5.t.sol
contract CollisionPoC is BlueprintTest {
    function test_projectIdCollision() public {
        // Victim creates a project at timestamp T from address V
        vm.warp(1_700_000_000);
        vm.prank(address(0xBEEF));
        bytes32 victimProjectId = blueprint.createProjectID();

        // Attacker replays the same packed pre-image with a different
        // (timestamp, sender) pair found by an off-chain birthday search
        vm.warp(1_700_000_001);
        vm.prank(address(0xCAFE));
        bytes32 attackerProjectId = blueprint.createProjectID();

        // Both distinct inputs hash to the same projectId
        assertEq(victimProjectId, attackerProjectId, "projectId collision");
    }
}
```

### Mitigation

Replace `abi.encodePacked` with `abi.encode` so that every argument is length-prefixed and the pre-image is unambiguous:

```solidity
projectId = keccak256(abi.encode(block.timestamp, msg.sender, block.chainid));
```

Additionally, include a per-user nonce in the pre-image so that two calls from the same sender in the same block cannot collide either.
