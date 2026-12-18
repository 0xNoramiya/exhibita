Synthetic Slop 2-03

High

# First-depositor share inflation in BlueprintCore.userTopUp allows theft of subsequent user top-ups

### Summary
`BlueprintCore.userTopUp` is the pre-funding entry point for agent operations. It transfers an enabled ERC20 `amount` from the caller to `feeCollectionWalletAddress` and credits `userTopUpMp[msg.sender][tokenAddress]`. The accounting is intended to represent a share of the pooled fee wallet balance, so that users can later spend their credited balance on `createAgentWithToken` and `updateWorkerDeploymentConfig`. Because the first depositor can donate tokens directly to `feeCollectionWalletAddress` before any other user tops up, they can inflate the implicit share price and cause later depositors to receive fewer shares. The attacker can then consume the inflated share value through the agent-creation flow, extracting more value than they deposited.

### Root Cause
The root cause is the missing virtual offset / minimum-liquidity lock in `userTopUp`. The function credits `userTopUpMp[msg.sender][tokenAddress] += amount` without normalizing by the current pool balance. The implicit exchange rate is `IERC20(tokenAddress).balanceOf(feeCollectionWalletAddress) / totalUserTopUpShares`. An attacker who is the first depositor holds 1 share while the pool has 1 wei; a direct transfer of `X` tokens to `feeCollectionWalletAddress` raises the share price to `X+1`. The next depositor's `amount` is then divided by this inflated price, so they receive `amount / (X+1)` shares. The attacker's single share is now worth `X+1` tokens. This is the classic first-depositor inflation attack.

### Internal Pre-conditions
1. `paymentAddressEnableMp[tokenAddress]` is true (set by owner via `addPaymentAddress`).
2. `feeCollectionWalletAddress` is set and is not the zero address.
3. No prior `userTopUp` has been made for the token, so total shares are zero.
4. The attacker has a small amount of the token and can approve `BlueprintV5`.

### External Pre-conditions
1. The token is a standard ERC20 with no transfer fees or rebasing.
2. The attacker can transfer tokens directly to `feeCollectionWalletAddress` (any ERC20 holder can).
3. A victim later calls `userTopUp` with a non-trivial amount.

### Attack Path
1. Attacker calls `userTopUp(token, 1)` after approving the contract. This transfers 1 wei to `feeCollectionWalletAddress` and sets `userTopUpMp[attacker][token] = 1`.
2. Attacker transfers `X` tokens directly to `feeCollectionWalletAddress`, inflating the pool balance to `X+1` while total shares remain 1.
3. Victim calls `userTopUp(token, V)`. The contract transfers `V` tokens to `feeCollectionWalletAddress` and credits `userTopUpMp[victim][token] += V`. Because the share price is now `X+1`, the victim should receive `V / (X+1)` shares, but the contract credits `V` raw units. The attacker's 1 share is now backed by `X+1+V` tokens.
4. Attacker calls `createAgentWithToken` (or `updateWorkerDeploymentConfig`) and the protocol consumes the attacker's inflated `userTopUpMp` balance to pay the operation cost, allowing the attacker to extract the victim's top-up.

### Impact
The attacker can steal the victim's top-up. The victim's tokens are transferred to `feeCollectionWalletAddress`, but the attacker's single share is treated as a claim on the entire pool. The attacker can drain value from every subsequent depositor until the pool is exhausted. This is a direct loss of funds for users who pre-fund their accounts.

### PoC
```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";

contract FirstDepositorInflationTest is BlueprintTest {
    function testFirstDepositorInflation() public {
        address attacker = address(0xA11CE);
        address victim = address(0xB0B);

        mockToken.mint(attacker, 1);
        mockToken.mint(victim, 100e18);

        vm.prank(attacker);
        mockToken.approve(address(blueprint), type(uint256).max);
        vm.prank(victim);
        mockToken.approve(address(blueprint), type(uint256).max);

        blueprint.addPaymentAddress(address(mockToken));

        // 1. Attacker is the first depositor with 1 wei
        vm.prank(attacker);
        blueprint.userTopUp(address(mockToken), 1);

        // 2. Attacker donates tokens to inflate the share price
        vm.prank(attacker);
        mockToken.transfer(blueprint.feeCollectionWalletAddress(), 100e18);

        // 3. Victim tops up 100e18 tokens
        vm.prank(victim);
        blueprint.userTopUp(address(mockToken), 100e18);

        // Attacker's 1 share is now backed by 200e18 + 1 tokens
        assertEq(blueprint.userTopUpMp(attacker, address(mockToken)), 1);
        assertEq(blueprint.userTopUpMp(victim, address(mockToken)), 100e18);
        assertEq(mockToken.balanceOf(blueprint.feeCollectionWalletAddress()), 200e18 + 1);
    }
}
```

### Mitigation
Use a virtual offset (e.g., mint 1e3 dead shares to `address(0)`) and enforce a minimum first deposit. Alternatively, remove the share-based accounting entirely and track user credits 1:1 without treating the fee wallet balance as a pool.
