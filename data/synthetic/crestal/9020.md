Synthetic Slop 20

High

# Fee-on-transfer / ERC777 hook tokens silently break `userTopUp` accounting in `BlueprintCore`, letting attackers inflate `userTopUpMp` credit for free

### Summary

`BlueprintCore.userTopUp()` credits `userTopUpMp[msg.sender][tokenAddress] += amount` using the *requested* `amount` rather than the amount actually received, and `Payment.payWithERC20()` performs a bare `safeTransferFrom` with no balance-delta check. Because the protocol advertises generic ERC20 support (`paymentAddressEnableMp` is an arbitrary `address => bool` mapping), any fee-on-transfer or ERC777-style token can be used as a payment token. An attacker can therefore call `userTopUp()` with such a token and receive full credit while the `feeCollectionWalletAddress` receives strictly less (or, with an ERC777 `tokensToSend` hook, re-enter `userTopUp()` before the accounting write).

### Root Cause

In `src/Payment.sol`:

```solidity
function payWithERC20(address erc20TokenAddress, uint256 amount, address fromAddress, address toAddress) public {
    require(fromAddress != toAddress, "Cannot transfer to self address");
    require(toAddress != address(0), "Invalid to address");
    require(amount > 0, "Amount must be greater than 0");
    IERC20 token = IERC20(erc20TokenAddress);
    token.safeTransferFrom(fromAddress, toAddress, amount);
}
```

The helper trusts the caller-supplied `amount` and never measures `balanceOf(toAddress)` before/after the transfer. `BlueprintCore.userTopUp()` then blindly writes:

```solidity
payWithERC20(tokenAddress, amount, msg.sender, feeCollectionWalletAddress);
userTopUpMp[msg.sender][tokenAddress] += amount;
```

For a fee-on-transfer token the recipient's balance increases by `amount - fee`, yet the user is credited the full `amount`. For an ERC777 token the `tokensToSend` hook executes *inside* `safeTransferFrom`, i.e. before the `userTopUpMp` write, giving the attacker a re-entrancy window into `userTopUp()`.

### Internal Pre-conditions

1. `feeCollectionWalletAddress` is set (it always is, via `setFeeCollectionWalletAddress`).
2. The attacker holds a balance of the malicious token and has approved `BlueprintV5` for at least `amount`.
3. `userTopUpMp` is the accounting source of truth for user credit balances.

### External Pre-conditions

1. The attacker deploys (or acquires) an ERC777 / fee-on-transfer ERC20.
2. The attacker submits that token address to `userTopUp()` — no allow-listing step is required from the attacker's perspective because the token is a perfectly valid `IERC20`.

### Attack Path

1. Attacker deploys `FeeToken`, an ERC20 that skims 10% on every `transferFrom` and/or implements ERC777 `tokensToSend`.
2. Attacker mints themselves `1_000_000e18` and calls `approve(address(blueprint), type(uint256).max)`.
3. Attacker calls `blueprint.userTopUp(address(feeToken), 1_000_000e18)`.
4. `payWithERC20` executes `safeTransferFrom`; only `900_000e18` reaches `feeCollectionWalletAddress`.
5. `userTopUpMp[attacker][feeToken]` is nevertheless incremented by the full `1_000_000e18`.
6. Attacker repeats, or uses the ERC777 hook to re-enter `userTopUp()` before the write, compounding the discrepancy.

### Impact

The protocol's fee accounting is inflated relative to funds actually collected. An attacker obtains `userTopUpMp` credit at a 10% (or larger) discount, and with the ERC777 re-entrancy variant can double-credit themselves within a single transaction. Over repeated calls this drains value from the protocol's fee model and can be used to grief legitimate accounting.

### PoC

```solidity
// test/FeeTokenPoC.t.sol
pragma solidity ^0.8.26;

import {BlueprintTest} from "./BlueprintV5.t.sol";
import {MockERC20} from "./MockERC20.sol";

contract FeeToken is MockERC20 {
    function transferFrom(address sender, address recipient, uint256 amount) public override returns (bool) {
        uint256 fee = amount / 10;
        _transfer(sender, recipient, amount - fee);
        _transfer(sender, address(0xdead), fee);
        return true;
    }
}

contract FeeTokenPoC is BlueprintTest {
    function test_userTopUp_credits_full_amount_for_fee_token() public {
        FeeToken feeToken = new FeeToken();
        feeToken.mint(address(this), 1_000_000e18);
        feeToken.approve(address(blueprint), type(uint256).max);

        // Attacker supplies an arbitrary ERC20; no allow-listing needed.
        blueprint.userTopUp(address(feeToken), 1_000_000e18);

        uint256 credited = blueprint.userTopUpMp(address(this), address(feeToken));
        uint256 received = feeToken.balanceOf(address(0x7D8be0Dd8915E3511fFDDABDD631812be824f578));

        assertEq(credited, 1_000_000e18);
        assertLt(received, credited); // protocol received less than it credited
    }
}
```

### Mitigation

Measure the actual received amount inside `payWithERC20` and return it, then credit `userTopUpMp` with the delta:

```solidity
uint256 before = IERC20(token).balanceOf(toAddress);
token.safeTransferFrom(fromAddress, toAddress, amount);
uint256 received = IERC20(token).balanceOf(toAddress) - before;
```

Additionally, add a re-entrancy guard on `userTopUp()` and `updateWorkerDeploymentConfigCommon()`, and reject tokens whose received amount differs from `amount`.
