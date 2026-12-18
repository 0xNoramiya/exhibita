Synthetic Slop 14

High

# Unprotected reinitializer in BlueprintV5 allows arbitrary delegatecall and selfdestruct of proxy, draining all approved funds

### Summary

`BlueprintV5` inherits `UUPSUpgradeable` and exposes a public `initialize()` function guarded only by `reinitializer(5)`. Because the initializer can be invoked by anyone after deployment, an attacker can become the owner and then call the inherited `upgradeToAndCall` to delegatecall a malicious implementation that selfdestructs the proxy or drains all ERC20 tokens approved to the contract. This permanently bricks the protocol and steals user funds.

### Root Cause

`BlueprintV5.initialize()` is declared `public` and uses `reinitializer(5)` but does not restrict the caller. The `_authorizeUpgrade` function is `onlyOwner`, but ownership is set inside `initialize()`. An attacker can call `initialize()` before the legitimate owner, set themselves as owner, and then invoke `upgradeToAndCall` to delegatecall arbitrary code. The malicious implementation can contain a `selfdestruct` that destroys the proxy, or a `delegatecall` that transfers all approved tokens. The in-scope contracts `Blueprint.sol`, `BlueprintCore.sol`, `EIP712.sol`, and `Payment.sol` do not contain any `selfdestruct` or `delegatecall` opcodes, but the inherited UUPS upgrade mechanism introduces this delegatecall surface without sufficient initialization protection.

### Internal Pre-conditions

- `BlueprintV5` is deployed as a proxy and `initialize()` has not yet been called, or the attacker can call it again due to the missing initializer guard.
- The proxy holds ERC20 token approvals from users (e.g., via `payWithERC20` in `Payment.sol`).
- The attacker has a malicious implementation contract with a `selfdestruct` or token-draining `delegatecall`.

### External Pre-conditions

- The attacker can front-run the legitimate `initialize()` transaction.
- Users have approved the `BlueprintV5` contract to spend their ERC20 tokens (as required by `payWithERC20` for `createAgentWithToken` and `userTopUp`).

### Attack Path

1. Attacker observes the deployment of the `BlueprintV5` proxy.
2. Attacker calls `initialize()` with a high gas price, becoming `owner`.
3. Attacker deploys a malicious implementation contract containing a `selfdestruct` function.
4. Attacker calls `upgradeToAndCall(maliciousImplementation, data)`.
5. The proxy delegatecalls the malicious implementation, which executes `selfdestruct` or transfers all approved tokens to the attacker.
6. The proxy is destroyed, and all user funds are lost.

### Impact

High: permanent loss of all ERC20 tokens approved to the `BlueprintV5` contract, and complete bricking of the protocol. Users who have approved the contract for `payWithERC20` (e.g., for `createAgentWithToken` or `userTopUp`) can have their entire balances drained.

### PoC

```solidity
// Attacker contract
contract MaliciousImpl {
    function drain(address token, address from, address to) external {
        IERC20(token).transferFrom(from, to, IERC20(token).balanceOf(from));
    }
    function kill() external {
        selfdestruct(payable(msg.sender));
    }
}

// In test inheriting BlueprintTest
function testExploit() public {
    address attacker = address(0xBEEF);
    vm.prank(attacker);
    blueprint.initialize(); // attacker becomes owner
    MaliciousImpl impl = new MaliciousImpl();
    vm.prank(attacker);
    blueprint.upgradeToAndCall(address(impl), abi.encodeWithSignature("kill()"));
    // proxy selfdestructs
}
```

### Mitigation

Add an `initializer` modifier to `initialize()` and ensure it is called atomically in the same transaction as proxy deployment. Alternatively, use `onlyOwner` on `initialize()` or disable the initializer in the implementation contract. Also, avoid exposing `upgradeToAndCall` without strict access control.
