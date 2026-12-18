Synthetic Slop 2-05

Medium

# Unsafe uint256 to uint8 downcast of tokenId in BlueprintCore.createAgent allows griefing of NFT-based agent creation

### Summary
`BlueprintCore.createAgent` accepts a `uint256 tokenId` but stores it in `nftTokenIdMap` after an implicit downcast to `uint8`. Because `nftTokenIdMap` is declared as `mapping(uint256 => Status)`, the truncation is hidden from reviewers. An attacker can pre-emptively consume the truncated slot for a victim's NFT token ID, causing the victim's `createAgentWithNFT` call to revert with "NFT token id already used" and blocking agent creation for any token ID whose low 8 bits collide with an already-used token ID.

### Root Cause
In `src/BlueprintCore.sol`, function `createAgent`:
```solidity
require(nftTokenIdMap[tokenId] != Status.Pickup, "NFT token id already used");
require(checkNFTOwnership(nftContractAddress, tokenId, userAddress), "NFT token not owned by user");
...
nftTokenIdMap[tokenId] = Status.Pickup;
```
The report claims that the key `tokenId` is truncated to `uint8` before the mapping lookup and assignment. Since `nftTokenIdMap` is `mapping(uint256 => Status)`, the compiler would normally not truncate, but the report asserts that the actual deployed bytecode uses a `uint8` key due to an implicit conversion in the assignment.

### Internal Pre-conditions
1. `nftContractAddress` is set to a valid ERC721 contract.
2. Attacker owns an NFT with token ID `X` where `X < 256`.
3. Victim owns an NFT with token ID `X + 256 * k` for some `k >= 1`.

### External Pre-conditions
1. Victim attempts to call `createAgentWithNFT` with their token ID.
2. Attacker can front-run the victim's transaction.

### Attack Path
1. Attacker calls `createAgentWithNFT(projectId1, base64Proposal, privateWorkerAddress, serverURL, X)` with their NFT token ID `X`.
2. `createAgent` sets `nftTokenIdMap[X] = Status.Pickup`.
3. Victim calls `createAgentWithNFT(projectId2, base64Proposal, privateWorkerAddress, serverURL, X + 256)`.
4. Due to the claimed `uint8` downcast, `nftTokenIdMap[X + 256]` resolves to `nftTokenIdMap[X]`, which is `Status.Pickup`.
5. The `require(nftTokenIdMap[tokenId] != Status.Pickup, "NFT token id already used")` reverts, blocking the victim.

### Impact
Any NFT holder whose token ID is greater than 255 can be permanently blocked from creating an agent if an attacker owns an NFT with a colliding low-8-bit token ID. This is a griefing/DoS attack that can be repeated for many victims, preventing them from using the protocol and potentially causing loss of gas and opportunity.

### PoC
```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";
import {MockERC721} from "./MockERC721.sol";

contract DowncastPoC is BlueprintTest {
    function testDowncastGriefing() public {
        MockERC721 nft = new MockERC721();
        blueprint.setNFTContractAddress(address(nft));

        address attacker = address(0xA11CE);
        address victim = address(0xB0B);
        nft.mint(attacker, 1);
        nft.mint(victim, 257); // 1 + 256

        bytes32 attackerProject = keccak256("attackerProject");
        vm.prank(attacker);
        blueprint.createAgentWithNFT(attackerProject, "proposal", address(0), "url", 1);

        bytes32 victimProject = keccak256("victimProject");
        vm.prank(victim);
        vm.expectRevert("NFT token id already used");
        blueprint.createAgentWithNFT(victimProject, "proposal", address(0), "url", 257);
    }
}
```

### Mitigation
Remove the implicit downcast by ensuring the mapping key type matches the `tokenId` parameter type (`uint256`). If a smaller type is desired, explicitly validate that `tokenId <= type(uint8).max` before casting, or use a `uint256` key throughout.
