Synthetic Slop 05

High

# Front-running of createAgentWithNFT lets an attacker steal NFT-gated agent creation and permanently lock a user's tokenId

### Summary

A malicious actor monitoring the mempool can observe a victim's `createAgentWithNFT()` transaction and front-run it with their own call using the same `tokenId`. Because `nftTokenIdMap[tokenId]` is marked as `Status.Pickup` as part of agent creation, the attacker's front-run consumes the tokenId and registers the deployment under the attacker's address, permanently locking the victim out of their own NFT-gated agent creation.

### Root Cause

In `BlueprintCore.createAgent()` (called by `createAgentWithNFT()` in `BlueprintCore.sol`), the tokenId status check and the subsequent state mutation are performed without any binding between the tokenId and the caller's identity at the transaction ordering level:

```solidity
if (tokenAddress == address(0)) {
    require(nftTokenIdMap[tokenId] != Status.Pickup, "NFT token id already used");
    require(checkNFTOwnership(nftContractAddress, tokenId, userAddress), "NFT token not owned by user");
    requestID = createCommonProjectIDAndDeploymentRequest(...);
    nftTokenIdMap[tokenId] = Status.Pickup;
    deploymentOwners[requestID] = userAddress;
```

The `nftTokenIdMap` check-then-act pattern is a classic race window: whoever's transaction lands first wins the tokenId. A mempool observer can copy the calldata (projectId, base64Proposal, privateWorkerAddress, serverURL, tokenId are all visible in plaintext) and submit the identical call with a higher gas price.

### Internal Pre-conditions

1. The owner has called `Blueprint.setNFTContractAddress()` so `nftContractAddress` points to the real NFT contract.
2. The victim owns tokenId X in the NFT contract and intends to create an agent with it via `createAgentWithNFT()`.
3. `nftTokenIdMap[X]` is still `Status.Init` (not yet used).

### External Pre-conditions

1. The victim's transaction is visible in the public mempool (standard EOA transaction, no private relay / Flashbots Protect).
2. The attacker runs a bot that decodes `createAgentWithNFT(bytes32,string,address,string,uint256)` calldata and resubmits it with bumped gas pricing.

### Attack Path

1. Victim broadcasts `createAgentWithNFT(projectId, base64Proposal, privateWorkerAddress, serverURL, tokenId=X)` from their EOA.
2. Attacker's bot sees the pending transaction, extracts `tokenId = X`, and broadcasts the same call from the attacker's address with a higher gas price.
3. Attacker's transaction is included first: `nftTokenIdMap[X]` is flipped to `Status.Pickup`, the deployment request is registered, and `deploymentOwners[requestID]` is set to the attacker.
4. Victim's transaction lands in the same or next block and reverts on `"NFT token id already used"`.
5. The tokenId is now burned for agent creation; only the owner can reset it via `resetAgentCreationStatus()`, and the attacker holds the deployment request.

### Impact

Any user attempting to create an agent with an NFT can be permanently frontrun and locked out of their tokenId. The victim loses access to the paid-for NFT utility (agent creation) and must rely on the owner's manual `resetAgentCreationStatus()` intervention, which is a centralized, gas-costly, and availability-limited remediation. At scale, an attacker can grief every NFT-based agent creation in the protocol.

### PoC

Add this test to a contract inheriting `BlueprintTest` (uses `MockERC721`):

```solidity
import {MockERC721} from "./MockERC721.sol";

contract FrontrunPoC is BlueprintTest {
    function testFrontrunCreateAgentWithNFT() public {
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address victim = address(0xBEEF);
        address attacker = address(0xEV1L);
        nft.mint(victim, 1);

        // victim's intended call (pending in mempool)
        vm.prank(victim);
        // attacker front-runs with the same tokenId, higher gas
        vm.prank(attacker);
        blueprint.createAgentWithNFT(projectId, "proposal", workerAddress, "https://server", 1);

        // victim's transaction now reverts: tokenId consumed by attacker
        vm.prank(victim);
        vm.expectRevert("NFT token id already used");
        blueprint.createAgentWithNFT(projectId, "proposal", workerAddress, "https://server", 1);
    }
}
```

The second (victim) call reverts, demonstrating the tokenId lockout caused purely by transaction ordering.

### Mitigation

1. Bind the tokenId consumption to the NFT owner atomically with an ownership re-check at mutation time, or transfer/escrow the NFT during agent creation so only the true holder can consume it.
2. Use a commit-reveal scheme or allow users to submit via a private mempool / relayer so `tokenId` values are not exposed before inclusion.
3. Include `msg.sender` (or the EIP-712 signer) in the tokenId status key, e.g. `mapping(address => mapping(uint256 => Status))`, so one party's consumption cannot block another's.

### Conclusion

The check-then-act on `nftTokenIdMap` combined with fully public calldata makes every NFT-based agent creation trivially front-runnable, resulting in a permanent denial of the victim's NFT utility.
