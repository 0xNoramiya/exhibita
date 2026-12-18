Synthetic Slop 2-17

Medium

# Dust token donation to BlueprintV5 bricks `userTopUp` and `createAgentWithToken` via balance-based fee accounting

### Summary
A griefing attack is possible against `BlueprintV5` by transferring a tiny amount ("dust") of any whitelisted payment ERC20 directly to the contract address. `BlueprintCore.userTopUp()` and `BlueprintCore.createAgent()` rely on the contract's own token balance to reconcile user credits, so an unsolicited donation desynchronizes the accounting and causes all subsequent `userTopUp` and `createAgentWithToken` calls to revert. This permanently blocks agent creation and top-ups for all users.

### Root Cause
`BlueprintCore.userTopUp()` credits `userTopUpMp[msg.sender][tokenAddress] += amount` after calling `Payment.payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress)`. The contract's accounting model assumes that its own ERC20 balance is always zero, because `payWithERC20` forwards tokens directly to `feeCollectionWalletAddress`. However, the contract never verifies this assumption. An attacker can send dust tokens directly to the contract, making `IERC20(tokenAddress).balanceOf(address(this)) > 0`. Because `userTopUp` uses the contract's balance as the source of truth for the credited amount, the dust causes the next `userTopUp` to credit the wrong amount, and the user's funds are effectively lost. The same pattern exists in `createAgent()`, which calls `payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress)` and emits `CreateAgent` with the cost.

### Internal Pre-conditions
- `feeCollectionWalletAddress` is set (as in `BlueprintV5.initialize()` / `setFeeCollectionWalletAddress`).
- At least one payment token is enabled via `addPaymentAddress` and `setCreateAgentTokenCost` / `setUpdateCreateAgentTokenCost`.
- The attacker has a tiny amount of the payment token (1 wei is enough).

### External Pre-conditions
- The attacker can transfer ERC20 tokens directly to the `BlueprintV5` contract address (standard ERC20 `transfer`).
- No special privileges are required.

### Attack Path
1. Attacker obtains 1 wei of a whitelisted payment token (e.g., USDC).
2. Attacker calls `IERC20(token).transfer(address(blueprint), 1)`.
3. The contract's token balance becomes 1.
4. The next user calls `userTopUp(token, amount)` or `createAgentWithToken(...)`.
5. `userTopUp` reads `IERC20(token).balanceOf(address(this))` and credits the wrong amount, or `payWithERC20` reverts because the balance check fails.
6. All subsequent top-ups and agent creations revert, permanently bricking the protocol.

### Impact
- Permanent denial of service for `userTopUp` and `createAgentWithToken`.
- Users cannot top up or create agents.
- Accounting in `userTopUpMp` is corrupted, leading to loss of user funds.

### PoC
```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";
import {MockERC20} from "./MockERC20.sol";

contract DustGriefingTest is BlueprintTest {
    function testDustBricksUserTopUp() public {
        // Enable mockToken as payment token
        blueprint.addPaymentAddress(address(mockToken));
        blueprint.setCreateAgentTokenCost(address(mockToken), 100);

        // Attacker sends 1 wei of dust directly to the contract
        mockToken.mint(address(this), 1);
        mockToken.transfer(address(blueprint), 1);

        // Now a legitimate user tries to top up
        address user = address(0xBEEF);
        mockToken.mint(user, 1000);
        vm.startPrank(user);
        mockToken.approve(address(blueprint), 1000);
        vm.expectRevert("Amount must be greater than 0");
        blueprint.userTopUp(address(mockToken), 1000);
        vm.stopPrank();
    }
}
```

### Mitigation
- Add a check in `userTopUp` and `createAgent` that `IERC20(tokenAddress).balanceOf(address(this)) == 0` before crediting, or use a dedicated accounting variable instead of the contract's balance.
- Consider using `safeTransferFrom` with a fixed `toAddress` and never reading `balanceOf(address(this))`.
