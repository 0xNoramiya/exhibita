Synthetic Slop 17

High

# ECDSA signature malleability in `getSignerAddress()` enables replay of `createAgentWithTokenWithSig()` and double-charges users

### Summary

The `EIP712.getSignerAddress()` function in `src/EIP712.sol` recovers the signer from an arbitrary 65-byte `r || s || v` blob using `ECDSA.recover(hash, signature)`. Because the secp256k1 curve is symmetric with respect to the x-axis, for every valid signature `(r, s, v)` there exists a second, equally valid signature `(r, n - s, 27/28 flipped)` that recovers the *same* signer address for the *same* digest. An attacker observing a user's signature on-chain can trivially derive this flipped variant and replay it, causing the user's agent-creation payment to be executed twice (or arbitrarily many times, since no signature is ever marked as consumed).

### Root Cause

In `src/EIP712.sol`:

```solidity
function getSignerAddress(bytes32 hash, bytes memory signature) public pure returns (address) {
    address signerAddr = ECDSA.recover(hash, signature);
    require(signerAddr != address(0), "Invalid signature");
    return signerAddr;
}
```

There is no canonicality check on the `s` value of the signature. The EIP-2 / secp256k1 canonical form requires `s <= n / 2` (where `n` is the curve order), but nothing here enforces it, and no nonce or spent-signature mapping exists anywhere in `BlueprintCore`. All of the `*WithSig` entry points (`createProjectIDAndProposalRequestWithSig`, `createProjectIDAndDeploymentRequestWithSig`, `createAgentWithTokenWithSig`, `createAgentWithWhitelistUsersWithSig`, `createAgentWithSigWithNFT`) therefore accept two distinct byte strings authorizing the same operation.

### Internal Pre-conditions

1. The owner has called `Blueprint.addPaymentAddress(tokenAddress)` and `Blueprint.setCreateAgentTokenCost(tokenAddress, cost)` with `cost > 0`.
2. The fee collection wallet is set via `setFeeCollectionWalletAddress`.
3. A user signs a `DeploymentRequest` EIP-712 digest authorizing `createAgentWithTokenWithSig` and the relayer submits it on their behalf (the intended gasless flow).

### External Pre-conditions

1. The user has approved the `BlueprintV5` proxy to spend at least `2 * cost` of the payment token (a normal, prudent approval for a relayer they use repeatedly).
2. An attacker (e.g., a malicious or compromised relayer, or any MEV bot copying calldata from the mempool) can see the original signature bytes in the transaction calldata.

### Attack Path

1. User Alice signs the digest for `createAgentWithTokenWithSig(projectId, base64Proposal, worker, serverURL, tokenAddress)` and hands the signature to a relayer.
2. The relayer (or a mempool observer) submits the transaction; `createAgent` executes `payWithERC20(tokenAddress, cost, alice, feeCollectionWalletAddress)`, pulling `cost` tokens from Alice.
3. The attacker takes the emitted signature `(r, s, v)` and computes the malleable twin `(r, n - s, 27)` — a purely off-chain arithmetic operation requiring no private key.
4. The attacker calls `createAgentWithTokenWithSig` again with the identical parameters and the flipped signature. `getSignerAddress` recovers Alice's address from the *different* signature bytes, so the call passes all checks, and `payWithERC20` transfers another `cost` tokens from Alice to the fee wallet.
5. Because the signature bytes differ, any future on-chain deduplication (e.g., a `usedSignature` mapping) would also not catch this. Alice is charged repeatedly until her allowance or balance is exhausted.

### Impact

Direct loss of user funds: every observed agent-creation signature can be replayed at least once (via the malleable twin) and, absent any signature-consumption tracking, indefinitely, each time transferring `paymentOpCostMp[token][CREATE_AGENT_OP]` from the victim to the fee collection wallet. This also breaks the gasless-relayer UX the protocol is built around, since users must expose signatures to third parties.

### PoC

Add the following test to a contract inheriting `BlueprintTest` (from `test/BlueprintV5.t.sol`):

```solidity
function testMalleableReplayDoubleCharge() public {
    address alice = vm.addr(0xA11CE);
    mockToken.mint(alice, 1000e18);
    vm.prank(alice);
    mockToken.approve(address(blueprint), type(uint256).max);

    blueprint.addPaymentAddress(address(mockToken));
    blueprint.setCreateAgentTokenCost(address(mockToken), 10e18);

    (bytes memory sig, ) = generateSignature(projectId, "proposal", "https://server");

    // first, legitimate call
    blueprint.createAgentWithTokenWithSig(projectId, "proposal", dummyAddress, "https://server", address(mockToken), sig);
    assertEq(mockToken.balanceOf(alice), 990e18);

    // derive malleable twin: flip s -> n - s, flip v
    bytes32 r;
    bytes32 s;
    uint8 v;
    assembly {
        r := mload(add(sig, 32))
        s := mload(add(sig, 64))
        v := byte(0, mload(add(sig, 96)))
    }
    bytes32 n = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141;
    bytes32 s2 = n - s;
    uint8 v2 = v == 27 ? 28 : 27;
    bytes memory sig2 = abi.encodePacked(r, s2, v2);

    // replay: same signer recovered, Alice charged again
    blueprint.createAgentWithTokenWithSig(projectId, "proposal2", dummyAddress, "https://server", address(mockToken), sig2);
    assertEq(mockToken.balanceOf(alice), 980e18); // double charged
}
```

### Mitigation

Enforce canonical low-s signatures in `getSignerAddress` by reverting when `uint256(s) > secp256k1n / 2`, and additionally track consumed digests (or include a per-signer nonce in the EIP-712 struct hash) so that any single authorization can only ever be executed once.
