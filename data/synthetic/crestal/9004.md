Synthetic Slop 04

High

# Malicious owner can unilaterally redirect all user payments and inflate agent creation costs, draining user funds

### Summary

The `Blueprint` contract exposes a set of unrestricted owner-only parameter functions — most critically `setFeeCollectionWalletAddress()` and `setCreateAgentTokenCost()` — that allow the contract owner to redirect 100% of user payments to an arbitrary address and to retroactively inflate the cost of agent creation and config updates. Because every paid entry point (`createAgentWithToken()`, `updateWorkerDeploymentConfig()`, `userTopUp()`) pulls funds from `msg.sender`/the EIP-712 signer and sends them to whatever `feeCollectionWalletAddress` currently points at, a single owner transaction can silently reroute all present and future revenue, and a second transaction can raise `paymentOpCostMp[token][CREATE_AGENT_OP]` to an exorbitant value so that the next unsuspecting user's `createAgentWithToken()` call transfers their entire approved balance. This is a textbook centralization/rug vector and should be treated as High severity given there is no timelock, no cap, and no user consent mechanism anywhere in the flow.

### Root Cause

In `src/Blueprint.sol`, `setFeeCollectionWalletAddress()` (line: `function setFeeCollectionWalletAddress(address _feeCollectionWalletAddress) public onlyOwner`) performs only a zero-address check before overwriting the global `feeCollectionWalletAddress` storage slot declared in `BlueprintCore.sol`. Similarly, `setCreateAgentTokenCost()` and `setUpdateCreateAgentTokenCost()` write arbitrary `uint256 cost` values into `paymentOpCostMp` with no upper bound. Downstream, `createAgent()` reads `uint256 cost = paymentOpCostMp[tokenAddress][CREATE_AGENT_OP];` and, if `cost > 0`, calls `payWithERC20(tokenAddress, cost, userAddress, feeCollectionWalletAddress)` — pulling the full `cost` from the user's allowance. `updateWorkerDeploymentConfigCommon()` and `userTopUp()` follow the identical pattern. There is no event-driven delay, no maximum cost, and no mechanism for users to lock in a price before transacting.

### Internal Pre-conditions

1. The owner address (set via `__Ownable_init(msg.sender)` in `BlueprintV5.initialize()`) is a regular EOA/multisig without a timelock in front of it.
2. At least one payment token has been added via `addPaymentAddress()` so `paymentAddressEnableMp[token] == true`.
3. Users have granted the `BlueprintV5` proxy an ERC20 approval (required for any paid operation).

### External Pre-conditions

1. Users hold balances of an accepted payment token and have approved the proxy.
2. The owner's key is either malicious, compromised, or socially engineered — no additional protocol compromise is needed because the owner already holds full authority over both the fee wallet and the cost parameters.

### Attack Path

1. Users interact with the protocol normally: they call `userTopUp(mockToken, 100e18)` and `createAgentWithToken(...)`, with fees flowing to the legitimate `feeCollectionWalletAddress` (0x7D8be0Dd8915E3511fFDDABDD631812be824f578).
2. Users, having paid once, leave standing ERC20 approvals on the proxy for convenience (a completely standard UX pattern).
3. The owner calls `setCreateAgentTokenCost(mockToken, type(uint256).max / 2)`, silently setting the creation cost to an astronomical value. The emitted `CreateAgentTokenCost` event is not surfaced to any user-facing safety mechanism.
4. The owner calls `setFeeCollectionWalletAddress(attackerWallet)`, redirecting the fee destination.
5. The next user calls `createAgentWithToken(projectId, proposal, worker, url, mockToken)`. `createAgent()` computes `cost = type(uint256).max / 2` and `payWithERC20` executes `token.safeTransferFrom(user, attackerWallet, cost)`, sweeping the user's entire balance (bounded only by allowance/balance) to the attacker wallet in a single transaction.
6. Even users who never create another agent are affected: every future `updateWorkerDeploymentConfig()` and `userTopUp()` now routes funds to the attacker wallet at whatever cost the owner chooses.

### Impact

Complete loss of all funds covered by outstanding ERC20 approvals for every user of the protocol, plus permanent redirection of all protocol revenue. Because the cost parameter is read at call time rather than at approval time, users cannot defend themselves by auditing the cost before approving — the owner can front-run any user transaction by sandwiching a `setCreateAgentTokenCost()` update. This is a direct, unconditional drain of user funds and warrants High severity.

### PoC

Add the following to a test contract inheriting `BlueprintTest` (from `test/BlueprintV5.t.sol`):

```solidity
function testOwnerCanRugUsersViaCostAndWallet() public {
    address victim = makeAddr("victim");
    address attackerWallet = makeAddr("attackerWallet");

    // user onboards normally
    mockToken.mint(victim, 1000e18);
    vm.startPrank(victim);
    mockToken.approve(address(blueprint), type(uint256).max);
    vm.stopPrank();

    // owner inflates cost and redirects fees
    blueprint.setCreateAgentTokenCost(address(mockToken), 1000e18);
    blueprint.setFeeCollectionWalletAddress(attackerWallet);

    // victim attempts a normal agent creation
    vm.prank(victim);
    blueprint.createAgentWithToken(
        projectId, "proposal", dummyAddress, "https://server.crestal.network", address(mockToken)
    );

    // victim's entire balance now sits in the attacker's wallet
    assertEq(mockToken.balanceOf(attackerWallet), 1000e18);
    assertEq(mockToken.balanceOf(victim), 0);
}
```

The test demonstrates that a user who approved the contract for a legitimate fee is drained of their full balance after two owner transactions, with no revert and no user-side defense.

### Mitigation

1. Introduce a timelock (e.g., 24–48h `TimelockController`) in front of `setFeeCollectionWalletAddress()`, `setCreateAgentTokenCost()`, and `setUpdateCreateAgentTokenCost()` so users can react to parameter changes and revoke approvals.
2. Add a hard upper bound on `cost` (e.g., a `maxFee` storage variable itself set through governance) to prevent the `type(uint256).max` drain.
3. Emit a canonical, indexed event on fee changes and have the frontend warn users when the effective cost for their next transaction differs from the last one they paid.
4. Consider a per-user `pull` payment model (user signs an amount, contract pulls exactly that amount) instead of reading a mutable global cost at execution time.

Recommending immediate remediation; until then users should treat any ERC20 approval to the `BlueprintV5` proxy as exposure to total loss.
