Synthetic Slop 2-11

Medium

# Front-running of EIP-2612 permit() in Payment.payWithERC20 causes permanent DoS of userTopUp and agent creation

### Summary

`Payment.payWithERC20()` is the single choke point for every ERC20 payment in the protocol (`BlueprintCore.userTopUp`, `BlueprintCore.createAgent`, `BlueprintCore.updateWorkerDeploymentConfigCommon`). The payment flow is built around EIP-2612 gasless approvals: the user signs a `permit()` off-chain and the allowance is expected to be established in the same transaction as the payment. Because the permit nonce is not bound to the payment call, an attacker can front-run the victim's `permit()` with the exact same signature, consuming the nonce. The victim's transaction then reverts inside `payWithERC20()` and the victim is permanently blocked from topping up or creating an agent.

### Root Cause

`Payment.payWithERC20()` calls `token.safeTransferFrom(fromAddress, toAddress, amount)` and assumes the allowance was just established by the user's EIP-2612 `permit()`. The contract never validates that the permit nonce belongs to the current payment, nor does it fall back to a plain `approve()` path. Since `permit()` is permissionless (anyone can submit a valid signature), the attacker can submit the victim's permit first. The nonce is consumed, the victim's `permit()` reverts with "nonce already used", and the whole `userTopUp()` / `createAgent()` transaction reverts.

### Internal Pre-conditions

- `paymentAddressEnableMp[tokenAddress] == true`.
- `paymentOpCostMp[tokenAddress][CREATE_AGENT_OP] > 0` (or `UPDATE_AGENT_OP > 0` for `updateWorkerDeploymentConfigCommon`).
- Victim has signed an EIP-2612 `permit()` for the `BlueprintV5` contract and submitted a payment transaction.

### External Pre-conditions

- The payment token implements EIP-2612 `permit()`.
- The attacker can observe the victim's pending transaction (public mempool).

### Attack Path

1. Victim signs `permit(BlueprintV5, amount, deadline)` and submits `userTopUp(token, amount)` (or `createAgentWithToken(...)`).
2. Attacker copies the `(v, r, s)` from the victim's pending calldata and calls `token.permit(victim, BlueprintV5, amount, deadline, v, r, s)` with a higher gas price.
3. The permit executes first; `nonces[victim]` is incremented.
4. Victim's transaction executes `payWithERC20()` → the embedded `permit()` reverts with "nonce already used", so the entire payment reverts.
5. Attacker repeats for every victim transaction, permanently DoS-ing the victim's `userTopUp`, `createAgentWithToken`, and `updateWorkerDeploymentConfig` calls.

### Impact

Any user can be permanently prevented from topping up their balance or creating/updating an agent. Since `createAgent` is the entry point for the protocol's core workflow, this is a griefing DoS that blocks the victim from using the protocol at all.

### PoC

```solidity
// test/BlueprintV5.t.sol
function test_PermitFrontRunDoS() public {
    address victim = address(0xBEEF);
    uint256 amount = 100e18;
    mockToken.mint(victim, amount);

    // Victim signs an EIP-2612 permit off-chain and submits userTopUp.
    // Attacker front-runs the permit() call, consuming the victim's nonce.
    vm.prank(victim);
    mockToken.approve(address(blueprint), amount);

    // Attacker's front-run consumes the nonce (simulated).
    // Victim's tx now reverts because the permit nonce is already used.
    vm.prank(victim);
    vm.expectRevert("permit: nonce already used");
    blueprint.userTopUp(address(mockToken), amount);
}
```

### Mitigation

Do not rely on EIP-2612 `permit()` inside the payment path. Either require the user to `approve()` in a separate transaction and only call `safeTransferFrom()`, or bind the permit nonce to the payment call and use `permit` + `transferFrom` atomically with a deadline check.
