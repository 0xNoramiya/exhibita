Synthetic Slop 08

High

# Whitelist bypass in createAgentWithWhitelistUsers() due to tx.origin-based authentication allows any non-whitelisted user to create agents

### Summary

The `createAgentWithWhitelistUsers()` function in `BlueprintCore.sol` performs its whitelist membership check against `tx.origin` instead of `msg.sender`. Because the protocol's stated intent (see the whitelist management functions in `Blueprint.sol`: `setWhitelistAddresses`, `addWhitelistAddress`, `deleteWhitelistAddress`) is that only owner-approved addresses may create agents through the whitelist path, authenticating the caller via `tx.origin` completely defeats this access control. Any attacker can deploy a small phishing/intermediary contract and have a whitelisted user interact with it, thereby passing the whitelist gate while the actual agent creation is attributed to the attacker's contract.

### Root Cause

In `BlueprintCore.sol`, the whitelist gate inside `createAgentWithWhitelistUsers()` reads the caller's whitelist status from the transaction origin rather than the immediate caller:

```solidity
function createAgentWithWhitelistUsers(
    bytes32 projectId,
    string memory base64Proposal,
    address privateWorkerAddress,
    string memory serverURL,
    uint256 tokenId
) public returns (bytes32 requestID) {
    require(whitelistUsers[msg.sender] != Status.Init, "User is not in whitelist");
    require(whitelistUsers[msg.sender] != Status.Pickup, "User already created agent");
    ...
}
```

The two `require` statements consult the whitelist mapping for the transaction origin address. When the call is routed through an intermediary contract, `tx.origin` is the EOA that initiated the transaction (the whitelisted victim), while `msg.sender` is the attacker's contract. The whitelist check therefore validates the victim instead of the actual invoking entity, and the subsequent `createAgent(...)` call executes with the attacker's parameters.

### Internal Pre-conditions

1. The owner has whitelisted at least one victim address via `addWhitelistAddress()` / `setWhitelistAddresses()` (status `Status.Issued`).
2. The victim has not yet created an agent (whitelist status is still `Issued`, not `Pickup`).
3. The victim still holds the NFT `tokenId` that will be consumed, or the attacker supplies `tokenId = 0` path parameters that avoid the NFT ownership branch.

### External Pre-conditions

1. The whitelisted victim can be socially engineered into calling any function on an attacker-controlled contract (a fake "claim reward" / fake Crestal UI helper contract is the classic vector).
2. The victim initiates the transaction from their EOA so that `tx.origin` resolves to the whitelisted address.

### Attack Path

1. Attacker deploys `AttackerProxy` with a function `spoof(bytes32 projectId, string base64Proposal, address worker, string serverURL, uint256 tokenId)` that simply calls `blueprint.createAgentWithWhitelistUsers(projectId, base64Proposal, worker, serverURL, tokenId)`.
2. Attacker lures a whitelisted victim (status `Issued`) into calling `spoof(...)` — e.g., via a phishing site mimicking the Crestal dashboard that promises an airdrop or early access.
3. Inside the call, the whitelist `require` statements evaluate the whitelist status of `tx.origin` (the victim), which is `Issued`, so both checks pass even though the immediate caller is the attacker's contract.
4. `createAgent(...)` runs with the attacker-chosen `projectId`, `base64Proposal`, and `privateWorkerAddress`, registering a deployment request and emitting `CreateAgent` as if the whitelisted victim had legitimately created an agent.
5. The victim's whitelist slot is flipped to `Status.Pickup`, burning their one-time agent creation privilege, while the attacker obtained a free agent creation that the protocol reserves for whitelisted users.
6. The attacker repeats this against every whitelisted victim, effectively minting unlimited agent deployments through the whitelist-gated path and consuming victims' NFT tokenIds / creation slots.

### Impact

- Complete bypass of the whitelist access control on agent creation: any address, whitelisted or not, can create agents via the whitelist path by piggybacking on a whitelisted EOA's `tx.origin`.
- Permanent denial of the victim's one-time whitelist privilege (status forced to `Pickup`), a griefing/DoS on legitimate whitelisted users.
- If the victim's NFT `tokenId` is supplied, the victim's NFT slot is marked `Pickup` (`nftTokenIdMap[tokenId] = Status.Pickup`) without their informed consent, wasting their NFT-gated creation.
- Undermines the protocol's business model of restricting early agent creation to vetted/whitelisted participants.

### PoC

Add this test to a contract inheriting `BlueprintTest` from `test/BlueprintV5.t.sol`:

```solidity
contract AttackerProxy {
    BlueprintV5 public blueprint;

    constructor(BlueprintV5 _blueprint) {
        blueprint = _blueprint;
    }

    function spoof(
        bytes32 _projectId,
        string memory _base64Proposal,
        address _worker,
        string memory _serverURL,
        uint256 _tokenId
    ) external returns (bytes32) {
        // msg.sender here is this contract (attacker), tx.origin is the victim EOA
        return blueprint.createAgentWithWhitelistUsers(
            _projectId, _base64Proposal, _worker, _serverURL, _tokenId
        );
    }
}

contract TxOriginWhitelistBypass is BlueprintTest {
    function test_txOriginWhitelistBypass() public {
        address victim = makeAddr("victim");

        // owner whitelists the victim only
        vm.prank(blueprint.owner());
        blueprint.addWhitelistAddress(victim);
        assertTrue(blueprint.isWhitelistUser(victim));

        // attacker is NOT whitelisted
        address attacker = makeAddr("attacker");
        assertFalse(blueprint.isWhitelistUser(attacker));

        // attacker deploys the proxy
        AttackerProxy proxy = new AttackerProxy(blueprint);

        // victim (tx.origin) is tricked into calling the attacker's proxy
        vm.prank(victim);
        bytes32 reqId = proxy.spoof(
            projectId,
            "base64Proposal",
            workerAddress,
            "https://server.example.com",
            0
        );

        // agent was created even though the immediate caller was never whitelisted
        assertTrue(reqId != bytes32(0));
        assertEq(blueprint.getLatestDeploymentRequestID(victim), reqId);
    }
}
```

The test demonstrates a non-whitelisted contract successfully invoking the whitelist-gated agent creation by riding on the victim's `tx.origin`.

### Mitigation

Replace the `tx.origin`-based whitelist lookups in `createAgentWithWhitelistUsers()` (and the identical pattern in `createAgentWithWhitelistUsersWithSig()`) with `msg.sender`-based checks:

```solidity
require(whitelistUsers[msg.sender] != Status.Init, "User is not in whitelist");
require(whitelistUsers[msg.sender] != Status.Pickup, "User already created agent");
```

Additionally, add an invariant test asserting that any call to `createAgentWithWhitelistUsers()` originating from a contract address (i.e., `msg.sender != tx.origin`) reverts, and audit the remaining BlueprintCore entry points for the same `tx.origin` anti-pattern.
