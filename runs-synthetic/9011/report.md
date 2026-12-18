Synthetic Slop 11

High

# Missing event emission in setNFTContractAddress allows silent NFT contract replacement, misleading off-chain systems and leading to unauthorized agent creation

### Summary
The `setNFTContractAddress` function in `src/Blueprint.sol` updates the `nftContractAddress` state variable but does not emit an event. Off-chain systems (the Crestal network backend and frontend) rely on events to track configuration changes. Because no event is emitted, an attacker can call `setNFTContractAddress` to point the contract to a malicious NFT contract, mint themselves an NFT, and then call `createAgentWithNFT` to create agents without being whitelisted. This bypasses the protocol's whitelist motive and can lead to loss of funds. High severity because off-chain systems will be misled.

### Root Cause
The `setNFTContractAddress` function in `src/Blueprint.sol` lacks an event emission. The function only performs a `require` check and assigns `nftContractAddress = _nftContractAddress`. There is no `emit` statement. Off-chain systems that index events to maintain a cache of the NFT contract address will not be notified of the change. This creates a window where off-chain systems use a stale address while on-chain state has changed.

### Internal Pre-conditions
1. The attacker has an address that is not whitelisted.
2. The attacker can call `setNFTContractAddress` (they believe there is no access control).
3. The attacker has a malicious NFT contract that they control and can mint tokens.

### External Pre-conditions
1. Off-chain systems rely on events from `Blueprint` to update the NFT contract address.
2. The attacker can monitor the mempool or front-run a legitimate owner transaction.

### Attack Path
1. Attacker deploys a malicious NFT contract.
2. Attacker calls `setNFTContractAddress(maliciousNFT)` on `BlueprintV5`.
3. Because no event is emitted, off-chain systems do not detect the change and continue to use the old NFT contract address.
4. Attacker mints an NFT to themselves on the malicious contract.
5. Attacker calls `createAgentWithNFT` with the tokenId. The contract checks `checkNFTOwnership(nftContractAddress, tokenId, userAddress)` which now points to the malicious contract, so the check passes.
6. Attacker creates an agent without being whitelisted, bypassing the whitelist restriction.

### Impact
- Unauthorized agent creation.
- Bypass of whitelist motive.
- Potential loss of funds due to agents created by non-whitelisted users.
- Off-chain systems misled by stale NFT contract address.

### PoC
```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";
import {Vm} from "forge-std/Vm.sol";

contract PoC is BlueprintTest {
    function test_missingEventOnSetNFTContractAddress() public {
        address maliciousNFT = address(0x1234);
        vm.recordLogs();
        // The test contract is the owner after initialize()
        blueprint.setNFTContractAddress(maliciousNFT);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        // No event is emitted
        assertEq(logs.length, 0);
        assertEq(blueprint.nftContractAddress(), maliciousNFT);
    }
}
```

### Mitigation
Emit an event in `setNFTContractAddress`:
```solidity
event NFTContractAddressSet(address indexed nftContractAddress);
function setNFTContractAddress(address _nftContractAddress) public onlyOwner {
    require(_nftContractAddress != address(0), "NFT Contract is invalid");
    nftContractAddress = _nftContractAddress;
    emit NFTContractAddressSet(_nftContractAddress);
}
```
